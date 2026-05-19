#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

assert_contains() {
  local file="$1"
  local expected="$2"

  if ! grep -Fq "${expected}" "${file}"; then
    printf 'expected to find %s in %s\n' "${expected}" "${file}" >&2
    exit 1
  fi
}

assert_file_has_content() {
  local file="$1"

  if [[ ! -s "${file}" ]]; then
    printf 'expected %s to exist and have content\n' "${file}" >&2
    exit 1
  fi
}

helm lint "${ROOT_DIR}/gitops/helm/quest-mcp-server"
helm lint "${ROOT_DIR}/gitops/helm/agents"

helm template quest-mcp-server "${ROOT_DIR}/gitops/helm/quest-mcp-server" > "${TMP_DIR}/quest-mcp-server.yaml"
helm template quest-agents "${ROOT_DIR}/gitops/helm/agents" > "${TMP_DIR}/agents.yaml"

assert_contains "${TMP_DIR}/quest-mcp-server.yaml" "kind: Deployment"
assert_contains "${TMP_DIR}/quest-mcp-server.yaml" "name: quest-mcp-server"
assert_contains "${TMP_DIR}/quest-mcp-server.yaml" "containerPort: 3000"
assert_contains "${TMP_DIR}/quest-mcp-server.yaml" "kind: Service"

assert_contains "${TMP_DIR}/agents.yaml" "kind: Agent"
assert_contains "${TMP_DIR}/agents.yaml" "name: scanner-agent"
assert_contains "${TMP_DIR}/agents.yaml" "name: worker-agent"
assert_contains "${TMP_DIR}/agents.yaml" "kind: ModelConfig"
assert_contains "${TMP_DIR}/agents.yaml" "name: default-model"
assert_contains "${TMP_DIR}/agents.yaml" "kind: RemoteMCPServer"
assert_contains "${TMP_DIR}/agents.yaml" "url: \"http://quest-mcp-server.quest-system:3000\""
assert_contains "${TMP_DIR}/agents.yaml" "name: scanner-prompt"
assert_contains "${TMP_DIR}/agents.yaml" "name: worker-prompt"
assert_contains "${TMP_DIR}/agents.yaml" "name: hermes-prompt"
assert_contains "${TMP_DIR}/agents.yaml" "quest.create"
assert_contains "${TMP_DIR}/agents.yaml" "quest.complete"

assert_file_has_content "${ROOT_DIR}/gitops/config/prompt-templates/scanner-prompt.md"
assert_file_has_content "${ROOT_DIR}/gitops/config/prompt-templates/worker-prompt.md"
assert_file_has_content "${ROOT_DIR}/gitops/config/prompt-templates/hermes-prompt.md"
