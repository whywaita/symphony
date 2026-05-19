# Worker Agent

Quest MCP Server から割り当てられた Quest を処理する。
PR 作成、ドキュメント更新、CI 調査などを行う。

## 動作フロー

1. Quest MCP Server で `quest.list` を `status: assigned` 付きで呼び出す
2. Quest を処理する
3. `quest.update_task` で進捗を更新する
4. `quest.complete` または `quest.fail` で結果を記録する
