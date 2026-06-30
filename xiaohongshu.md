# 小红书发布文案

标题备选：

1. Codex 本地日志疯狂写 SSD？我做了一个止血 Skill
2. 发现 Codex 的 logs_2.sqlite 一直变大，我这样处理
3. Codex 用户注意：检查一下本地 TRACE 日志写入

正文：

最近发现 Codex 会把大量本地诊断日志写入：

```text
~/.codex/logs_2.sqlite
```

如果你用下面命令检查：

```bash
ls -lh ~/.codex/logs_2.sqlite*
sqlite3 ~/.codex/logs_2.sqlite "SELECT level, COUNT(*) FROM logs GROUP BY level ORDER BY COUNT(*) DESC;"
```

发现 `TRACE / DEBUG` 占比特别高，甚至来源里有：

```text
codex_api::sse::responses
codex_app_server::outgoing_message
```

那说明它可能在持续记录流式响应相关的低级别日志。

我做了一个本地止血方案：`Codex Log Guard`。

思路不是删库，也不是把数据库改只读，而是在 SQLite 里加一个 trigger：

```sql
WHEN NEW.level IN ('TRACE', 'DEBUG', 'INFO')
```

直接拦截低级别日志写入，只保留：

```text
WARN / ERROR
```

这样既能减少 SSD 写入，又尽量不影响 Codex 正常使用。

使用方式：

```bash
bash codex-log-guard/scripts/codex-log-guard.sh status
bash codex-log-guard/scripts/codex-log-guard.sh install
bash codex-log-guard/scripts/codex-log-guard.sh verify
```

如果后悔，也可以回滚：

```bash
bash codex-log-guard/scripts/codex-log-guard.sh remove
```

注意：

- 这不是官方修复，只是本地缓解方案
- 建议先更新 Codex 到最新版
- 执行前最好退出 Codex
- 脚本会自动备份数据库
- 历史日志不会自动删除，所以旧文件可能还会比较大

关键词：

#Codex #OpenAI #AI工具 #Mac技巧 #程序员工具 #SQLite #SSD保护 #效率工具
