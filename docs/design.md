# Quest-Based Development Assistance System Design

Status: Draft

## Overview

This document proposes a Quest-based development assistance system that runs on kagent. The system
monitors repositories, discovers improvement opportunities as Quests, and dispatches worker agents
to handle those Quests through pull requests, comments, or other tracked artifacts.

The proof of concept targets the whole `cycloud-io` GitHub organization. The long-term model is to
scope discovery and execution by GitHub App installation, so the same system can support multiple
organizations, repositories, or trust domains without sharing write credentials.

The human-facing entry point is `hermes-agent` on kagent. Humans use it to inspect Quests, provide
instructions, request changes, and understand current progress.

## Motivation

Coding agents work best when the unit of work is explicit, tracked, and recoverable. A repository can
contain many latent maintenance opportunities: stale documentation, issues without pull requests, and
recurring CI failures. Today these opportunities are usually discovered manually, and the context is
often lost between discovery, assignment, implementation, review, and follow-up.

The proposed system makes those opportunities first-class Quests:

- A scanner records a concrete improvement opportunity.
- A Quest MCP Server stores state, task progress, memory, and artifacts.
- Worker agents claim Quests and produce pull requests or failure reports.
- Humans use `hermes-agent`, GitHub, and optional Slack notifications to inspect and steer work.

The design is inspired by the STORES kuro model for repository-aware autonomous development, but it
keeps the initial scope smaller: discover, persist, assign, execute, and report Quests for the
`cycloud-io` organization.

## Goals / Non-Goals

### Goals

- Discover repository improvement opportunities and register them as durable Quests.
- Support the initial Quest types `doc_stale`, `issue_to_pr`, `ci_failure`, and `manual`.
- Provide a Quest MCP Server with CRUD-style tools usable by scanner, worker, and chat agents.
- Preserve enough Quest memory for workers to resume or hand off work without losing context.
- Default to pull request creation with human-controlled merge.
- Allow repository-level escalation to automatic merge through an explicit `auto_merge: true`
  policy.
- Use GitHub App authentication and installation-scoped tokens for repository access.
- Keep worker writes off the base branch.
- Prohibit agent self-modification.
- Expose a human chat interface through `hermes-agent` on kagent.

### Non-Goals

- Fully autonomous merging for every repository during the PoC.
- A general-purpose task management replacement for Linear, GitHub Issues, or Slack.
- A rich custom web UI for Quest management.
- Cross-organization multi-tenancy in the first PoC.
- A complete implementation of every scanner heuristic in the first deployable increment.
- Direct mutation of kagent or agent definitions by worker agents.

## Design Details

### High-Level Architecture

```mermaid
flowchart TB
    subgraph cluster["Kubernetes Cluster"]
        scanner["Scanner Agent\nDeclarative Agent\ncron trigger"]
        quest_mcp["Quest MCP Server\nkmcp deploy"]
        worker["Worker Agent(s)\nDeclarative Agent\ncron trigger"]
        hermes["hermes-agent\nchat interface"]

        scanner -- "MCP over HTTP\nquest.create" --> quest_mcp
        worker -- "quest.list\nquest.assign\nquest.update_task\nquest.complete / quest.fail" --> quest_mcp
        hermes -- "quest.list\nquest.get\nquest.update_memory\nquest.cancel" --> quest_mcp
    end

    github["GitHub\ncycloud-io org"]

    scanner -- "GitHub API\nGitHub App installation token" --> github
    worker -- "GitHub API\nbranch / PR / comment" --> github
```

### Components

| Component        | Responsibility                                                                            | kagent implementation                  |
| ---------------- | ----------------------------------------------------------------------------------------- | -------------------------------------- |
| Scanner Agent    | Monitors repositories, detects Quest candidates, and calls `quest.create`.                | Declarative Agent with a cron trigger. |
| Quest MCP Server | Stores Quests and exposes Quest tools for scanner, worker, and chat agents.               | `kmcp` deployment.                     |
| Worker Agent     | Claims assigned work, performs repository changes, opens PRs, and updates Quest progress. | Declarative Agent with a cron trigger. |
| `hermes-agent`   | Human chat interface for listing, inspecting, correcting, and cancelling Quests.          | Declarative Agent on kagent.           |

### Quest Lifecycle

```mermaid
stateDiagram-v2
    [*] --> discovered
    discovered --> pending
    pending --> assigned
    assigned --> in_progress
    in_progress --> completed
    in_progress --> failed
    assigned --> cancelled
    pending --> cancelled
    discovered --> cancelled
    completed --> [*]
    failed --> [*]
    cancelled --> [*]
```

Status meanings:

| Status        | Meaning                                                                                        |
| ------------- | ---------------------------------------------------------------------------------------------- |
| `discovered`  | A scanner or human found a candidate, but it has not been accepted for work.                   |
| `pending`     | The Quest is eligible for assignment.                                                          |
| `assigned`    | A worker is responsible for the Quest, but execution has not started or has not been observed. |
| `in_progress` | A worker is actively handling the Quest.                                                       |
| `completed`   | The Quest has produced its expected artifact, usually a pull request.                          |
| `failed`      | Execution was attempted but could not complete.                                                |
| `cancelled`   | A human or policy cancelled the Quest before completion.                                       |

### Quest Data Model

The Quest record is the shared contract between all agents.

```yaml
id: quest-20260519-001

requester:
  name: "whywaita"
  platform: slack | github | hermes-agent | scanner | auto
  platform_id: "U0123456789"
  source_url: "https://github.com/.../issues/42"

type: doc_stale | issue_to_pr | ci_failure | manual
status: discovered | pending | assigned | in_progress | completed | failed | cancelled
priority: low | medium | high | critical
repo: cycloud-io/shoes-label-router
created_at: "2026-05-19T14:00:00Z"
updated_at: "2026-05-19T14:05:00Z"
assigned_to: ""

title: "README.md architecture section is stale"
description: |
  The README architecture diagram does not reflect the deployment flow changed two months ago.

task_list:
  - id: task-1
    description: "Inspect the current deployment flow"
    status: done
  - id: task-2
    description: "Update the README architecture section"
    status: pending

artifacts:
  - type: pull_request
    url: "https://github.com/..."

memory: |
  ## Request
  Update the README architecture section.

  ## Current State
  The current deployment flow has been inspected.

  ## Work Notes
  Use config.yaml chartSources when updating the diagram.
```

Recommended implementation details:

- `id` should be generated by the Quest MCP Server, not by callers.
- `status`, `type`, and `priority` should be validated enums.
- `task_list.status` should use a small enum such as `pending`, `in_progress`, `done`, and
  `blocked`.
- `artifacts` should support at least `pull_request`, `issue_comment`, `commit`, `log`, and
  `report`.
- `memory` is append-friendly Markdown so agents can preserve reasoning, decisions, and handoff
  notes without introducing a complex nested schema.

### Storage Model

The PoC should use a persistent store owned by the Quest MCP Server. A relational store is the
default recommendation because Quest assignment and state transitions need transactional updates.

Minimum tables:

| Table             | Purpose                                                                           |
| ----------------- | --------------------------------------------------------------------------------- |
| `quests`          | Core Quest fields, current state, assignment, timestamps, and requester metadata. |
| `quest_tasks`     | Ordered task checklist entries.                                                   |
| `quest_artifacts` | Produced PRs, comments, reports, and external URLs.                               |
| `quest_events`    | Append-only audit log for state transitions and material updates.                 |

The append-only event log is important for debugging agent behavior, reconstructing handoffs, and
explaining why a Quest was cancelled or failed.

### Scanner Agent

The Scanner Agent periodically enumerates repositories in scope and creates Quests when a detector
finds a candidate. Detectors should be idempotent. Re-running a scanner must not create duplicate
Quests for the same underlying issue.

Initial detectors:

| Type          | Detection logic                                      | Frequency |
| ------------- | ---------------------------------------------------- | --------- |
| `doc_stale`   | Code changed without matching documentation updates. | Daily     |
| `issue_to_pr` | GitHub Issues without linked PRs, across all labels. | Daily     |
| `ci_failure`  | Recent repeated or reproducible CI failure patterns. | Hourly    |

Deduplication keys:

| Type          | Suggested key                                            |
| ------------- | -------------------------------------------------------- |
| `doc_stale`   | `{repo}:{doc_path}:{source_change_range}`                |
| `issue_to_pr` | `{repo}:issue:{issue_number}`                            |
| `ci_failure`  | `{repo}:workflow:{workflow_id}:failure_signature:{hash}` |

### Worker Agent

Worker Agents poll for assignable Quests, claim one Quest atomically, and update the Quest as work
progresses.

Expected execution loop:

1. Call `quest.list` with statuses such as `pending` and priority filters.
2. Call `quest.assign` to claim a Quest.
3. Call `quest.get` to retrieve full context.
4. Move to `in_progress` when repository work starts.
5. Update `task_list` and `memory` as facts are discovered.
6. Create a branch that is not the base branch.
7. Open a PR or produce a failure report.
8. Call `quest.complete` with artifacts or `quest.fail` with an actionable failure reason.

Workers must not:

- Push directly to the repository base branch.
- Modify their own kagent definitions, prompts, or deployment manifests.
- Broaden repository permissions beyond the installation token granted for the Quest.
- Continue execution after a Quest is `cancelled`.

### Human Interfaces

`hermes-agent` is the primary chat interface. It should support:

- Listing Quests by status, priority, repository, and type.
- Fetching Quest details, including current tasks, memory, and artifacts.
- Creating manual Quests.
- Updating Quest memory when a human provides extra constraints.
- Cancelling Quests.
- Requesting a retry after a failure.

GitHub remains the review and merge surface:

- Pull requests should include Quest context and link back to the Quest when a stable URL exists.
- PR comments can reference Quest memory to explain decisions.
- Human reviewers merge by default.

Slack is optional in the PoC:

- Notify on critical Quests.
- Notify when a worker fails a Quest.
- Notify when a PR is ready for review.

### Automation Levels

Default behavior is conservative:

```yaml
auto_merge: false
```

In default mode, the worker creates a PR and records it as an artifact. Humans review and merge.

Repositories can opt into full automation:

```yaml
auto_merge: true
```

`auto_merge: true` should require repository-level policy. The policy should include required
checks, allowed Quest types, rollback expectations, and an owner-approved list of files or areas
that may be modified automatically.

## API Design

The Quest MCP Server exposes tools over MCP HTTP. Tool names use the `quest.*` namespace.

### `quest.create`

Registers a Quest candidate.

Required input:

- `type`
- `repo`
- `title`
- `description`
- `priority`

Optional input:

- `requester`
- `source_url`
- `dedupe_key`
- `task_list`
- `memory`

Output:

- Created Quest summary.
- Existing Quest summary when `dedupe_key` matches an active Quest.

### `quest.list`

Lists Quests with filters.

Filters:

- `status`
- `type`
- `repo`
- `priority`
- `assigned_to`

Output:

- Ordered Quest summaries.
- Pagination cursor when needed.

### `quest.get`

Fetches a full Quest record by `id`.

Output:

- Quest core fields.
- Tasks.
- Artifacts.
- Memory.
- Recent events.

### `quest.assign`

Atomically assigns a Quest to a worker.

Input:

- `id`
- `worker_id`

Behavior:

- Only assign Quests in `pending` or `assigned` when assignment policy allows takeover.
- Transition to `assigned`.
- Return a conflict when another worker already owns the Quest.

### `quest.update_task`

Updates one task entry.

Input:

- `id`
- `task_id`
- `status`
- optional `description`

Behavior:

- Preserve event history.
- Reject updates for terminal Quests unless explicitly allowed for correction.

### `quest.update_memory`

Appends or replaces Quest memory.

Input:

- `id`
- `mode`: `append` or `replace`
- `memory`

Behavior:

- Prefer append for agent notes.
- Require higher privilege for replace.

### `quest.complete`

Marks a Quest as completed and records artifacts.

Input:

- `id`
- `artifacts`
- optional `memory`

Behavior:

- Transition to `completed`.
- Require at least one artifact unless the Quest type permits a report-only completion.

### `quest.fail`

Records an attempted but failed Quest.

Input:

- `id`
- `reason`
- optional `memory`
- optional `retryable`

Behavior:

- Transition to `failed`.
- Preserve enough context for a human or future worker to retry.

### `quest.cancel`

Cancels a Quest.

Input:

- `id`
- `reason`

Behavior:

- Transition to `cancelled`.
- Workers polling or executing this Quest must stop at the next cancellation check.

## Data Flow / Sequence

### Scanner-Created Quest

```mermaid
sequenceDiagram
    participant Scanner as Scanner Agent
    participant GitHub as GitHub API
    participant QuestMCP as Quest MCP Server
    participant Worker as Worker Agent
    participant Hermes as hermes-agent

    Scanner->>GitHub: List repositories and inspect signals
    GitHub-->>Scanner: Repository metadata, issues, runs, commits
    Scanner->>QuestMCP: quest.create(type, repo, title, description, priority, dedupe_key)
    QuestMCP-->>Scanner: Quest created or existing Quest returned
    Worker->>QuestMCP: quest.list(status=pending)
    Worker->>QuestMCP: quest.assign(id, worker_id)
    Worker->>GitHub: Create branch, commit changes, open PR
    Worker->>QuestMCP: quest.complete(artifacts=[pull_request])
    Hermes->>QuestMCP: quest.get(id)
    QuestMCP-->>Hermes: Quest state, tasks, memory, artifacts
```

### Human-Created Quest

```mermaid
sequenceDiagram
    participant Human
    participant Hermes as hermes-agent
    participant QuestMCP as Quest MCP Server
    participant Worker as Worker Agent
    participant GitHub as GitHub API

    Human->>Hermes: "Create a Quest for stale docs in repo X"
    Hermes->>QuestMCP: quest.create(type=manual, repo, title, description, requester)
    QuestMCP-->>Hermes: Quest summary
    Worker->>QuestMCP: quest.list(status=pending)
    Worker->>QuestMCP: quest.assign(id, worker_id)
    Worker->>GitHub: Implement and open PR
    Worker->>QuestMCP: quest.complete(artifacts=[pull_request])
    Hermes-->>Human: Quest completed with PR artifact
```

## Security Considerations

### GitHub Authentication

GitHub access should use a GitHub App. Each worker obtains an installation-scoped token for the
repositories required by the Quest.

Required properties:

- Tokens are short-lived.
- Tokens are scoped to the installation and repository.
- The Quest MCP Server does not store raw tokens in Quest memory.
- Scanner read permissions and Worker write permissions can be separated.

### File Access

Agents may read broadly within the target repository when required for task understanding. Writes
must be limited to worker-owned branches and must not target the base branch directly.

Recommended enforcement:

- Branch protection on the base branch.
- Worker policy that refuses direct base branch pushes.
- Repository allowlists for automatic merge.
- Review requirements for sensitive paths.

### Agent Self-Modification

Agents must not modify their own runtime definitions, prompts, kagent manifests, or deployment
configuration. This protects the automation boundary and prevents a Quest from silently expanding
the permissions or behavior of the agent that executes it.

The system should treat agent configuration repositories as protected paths unless a separate,
human-approved workflow explicitly handles agent changes.

### Quest Integrity

Quest state transitions should be validated server-side. Clients may request transitions, but the
Quest MCP Server owns the state machine.

The server should record:

- Actor identity.
- Previous and next status.
- Changed fields.
- Artifact additions.
- Failure and cancellation reasons.
- Timestamps.

## Operations

### Scheduling

Initial schedules:

| Agent                          | Schedule                                                        |
| ------------------------------ | --------------------------------------------------------------- |
| Scanner `doc_stale` detector   | Daily                                                           |
| Scanner `issue_to_pr` detector | Daily                                                           |
| Scanner `ci_failure` detector  | Hourly                                                          |
| Worker Agent                   | Frequent cron or event-driven poll, depending on kagent support |

### Observability

The PoC should emit structured logs for:

- Quest creation and deduplication.
- Assignment conflicts.
- State transitions.
- GitHub API failures.
- Worker completion and failure.
- Cancellation observed by a worker.

Metrics should include:

- Quests created by type.
- Time from `pending` to `assigned`.
- Time from `assigned` to terminal status.
- Completion rate by type and repository.
- Failure reasons by type.

### Rollout Plan

1. Deploy Quest MCP Server with persistent storage and read-only list/get paths.
2. Enable manual Quest creation through `hermes-agent`.
3. Enable Worker Agent for manual Quests with PR-only output.
4. Enable Scanner Agent for `issue_to_pr`.
5. Enable Scanner Agent for `ci_failure`.
6. Enable Scanner Agent for `doc_stale`.
7. Evaluate repository-level `auto_merge: true` only after enough PR-only runs have succeeded.

## Open Questions

- Which persistent store should the Quest MCP Server use for the PoC: PostgreSQL, SQLite with a
  persistent volume, or another platform-provided store?
- Where should repository-level policy live: a central Quest config, repository-local config, or
  GitHub App installation metadata?
- What is the exact deduplication window for `doc_stale` when documentation and code change in
  separate commits?
- Should `discovered` require human approval before becoming `pending`, or can scanner confidence
  promote some Quests automatically?
- What stable URL identifies a Quest for PR descriptions and GitHub comments?
- How should cancellation interrupt an already-running worker in kagent?
- Which Quest types are eligible for `auto_merge: true`, and what checks are mandatory?
- How should Slack notifications be routed when requester metadata is missing or came from
  `scanner`?

## References

- Linear issue `CIU-205`: Quest-based development assistance system design.
- STORES Product Blog: "STORES kuro no uragawa" (`https://product.st.inc/entry/2026/04/15/133306`).
- `SPEC.md`: Symphony service specification.
