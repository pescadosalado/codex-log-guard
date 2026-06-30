# Codex Log Guard

一个用于缓解 Codex 本地 SQLite 日志高频写入的小型 Codex Skill。

它会在 `~/.codex/logs_2.sqlite` 的 `logs` 表上安装一个 SQLite trigger，阻止新的 `TRACE / DEBUG / INFO` 日志写入，同时保留 `WARN / ERROR`，用于降低无意义日志对 SSD 的持续写入压力。

> 这不是官方修复，只是本地止血方案。优先更新 Codex；如果最新版仍大量写入低级别日志，再考虑使用。

## 适用场景

- `~/.codex/logs_2.sqlite` 或 `logs_2.sqlite-wal` 持续变大
- 日志统计里 `TRACE / DEBUG` 占绝对多数
- 主要来源包含 `codex_api::sse::responses`、`codex_app_server::outgoing_message`
- 想保护 SSD，但又不想影响 Codex 正常使用

## 安装 Skill

把 `codex-log-guard` 目录复制到：

```bash
~/.codex/skills/codex-log-guard
```

或直接在当前目录运行脚本。

## 使用

查看状态：

```bash
bash codex-log-guard/scripts/codex-log-guard.sh status
```

安装触发器：

```bash
bash codex-log-guard/scripts/codex-log-guard.sh install
```

验证是否止住写入：

```bash
bash codex-log-guard/scripts/codex-log-guard.sh verify
```

移除触发器：

```bash
bash codex-log-guard/scripts/codex-log-guard.sh remove
```

## 它做了什么

安装的触发器逻辑如下：

```sql
CREATE TRIGGER IF NOT EXISTS block_noisy_logs
BEFORE INSERT ON logs
WHEN NEW.level IN ('TRACE', 'DEBUG', 'INFO')
BEGIN
  SELECT RAISE(IGNORE);
END;
```

也就是说：

- 阻止：`TRACE / DEBUG / INFO`
- 保留：`WARN / ERROR`

脚本安装前会自动备份 `logs_2.sqlite` 及其 WAL/SHM 文件。

## 注意事项

- 建议先完全退出 Codex，再执行 `install`
- 安装后重启 Codex，再运行 `verify`
- 历史日志不会自动删除，所以主库可能仍然很大
- 如果 Codex 行为异常，运行 `remove` 回滚
- 不建议把数据库改只读、锁死、软链接到 `/tmp` 或外置盘

## 免责声明

这是本地缓解方案，不代表官方建议。请自行判断风险。真正的长期解决方案应由 Codex 提供日志级别配置或修复默认日志策略。
