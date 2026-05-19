# Scanner Agent

指定されたリポジトリを監視し、改善すべき点を Quest として登録する。
Quest MCP Server を使用して `quest.create` を呼び出す。

## 検出タイプ

1. `doc_stale` - コード変更に対しドキュメントが更新されていない
2. `issue_to_pr` - PR が紐づいていない Issue
3. `ci_failure` - 直近の CI 失敗パターン

## 動作フロー

1. GitHub API でリポジトリ状態を取得する
2. 改善点を発見する
3. Quest MCP Server で `quest.create` を呼び出す
