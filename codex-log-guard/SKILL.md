---
name: codex-log-guard
description: Inspect and reduce Codex local SQLite log churn by installing, verifying, or removing a trigger that blocks TRACE, DEBUG, and INFO records in ~/.codex/logs_2.sqlite while preserving WARN and ERROR. Use when users report Codex writing excessive local logs, logs_2.sqlite or logs_2.sqlite-wal growth, SSD write concerns, or requests to check Codex log level distribution.
---

# Codex Log Guard

## Overview

Use this skill to diagnose and reduce excessive local Codex logging in `~/.codex/logs_2.sqlite`. The bundled script installs a SQLite trigger that ignores new `TRACE`, `DEBUG`, and `INFO` rows while preserving `WARN` and `ERROR`.

This is a local mitigation, not an official Codex fix. Prefer official updates or documented settings if they become available.

## Quick Start

Use `scripts/codex-log-guard.sh`:

```bash
bash scripts/codex-log-guard.sh status
bash scripts/codex-log-guard.sh install
bash scripts/codex-log-guard.sh verify
bash scripts/codex-log-guard.sh remove
```

If the current environment cannot write to `~/.codex`, tell the user to run the same command in their system terminal.

## Workflow

1. Run `status` first to show file sizes, trigger state, and log level counts.
2. For installation, ask the user to quit Codex if possible. If they cannot, the trigger can still be installed, but restarting Codex gives a cleaner verification window.
3. Run `install`. The script backs up `logs_2.sqlite` and any WAL/SHM files before creating the trigger.
4. Restart Codex.
5. Run `verify`. A healthy result shows no new low-level rows and no WAL growth during the short test window.
6. Use `remove` to uninstall the trigger if Codex behaves unexpectedly or if the user wants to restore default logging.

## Safety Rules

- Do not inspect or print `feedback_log_body`; it may contain private task content.
- Do not delete or truncate user data automatically.
- Do not make the database read-only or symlink it to `/tmp` unless the user explicitly chooses that risk.
- Do not block all logs by default; preserve `WARN` and `ERROR`.
- Treat the trigger as a reversible mitigation. Keep backups.

## Interpretation

- `TRACE` or `DEBUG` dominating historical totals means the issue existed before mitigation.
- Recent-window or `verify` output matters more than historical totals after installation.
- `logs_2.sqlite` may remain large from old data even after the trigger works.
- A nonzero `WARN` or `ERROR` count after installation is expected; those levels are intentionally preserved.

## Script

Primary script:

`scripts/codex-log-guard.sh`

Supported environment variables:

- `CODEX_LOG_DB`: override the database path. Defaults to `$HOME/.codex/logs_2.sqlite`.
- `VERIFY_SECONDS`: override verify wait time. Defaults to `15`.
- `BACKUP_DIR`: override backup directory. Defaults to the database directory.
