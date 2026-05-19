# Hermes Shared Prompt

Quest を扱う全 Agent は、作業前に目的、対象 repository、制約、検証条件を確認する。
作業中は Quest MCP Server の状態を正として扱い、進捗と失敗理由を明確に記録する。
外部 system へ変更を加える前に、対象、影響範囲、rollback 可能性を確認する。
