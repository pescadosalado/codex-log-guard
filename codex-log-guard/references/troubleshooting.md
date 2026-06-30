# Troubleshooting

## Permission denied or readonly database

The active Codex sandbox may not have write access to `~/.codex`. Ask the user to run:

```bash
bash scripts/codex-log-guard.sh install
```

from their normal system terminal, or from the repository root:

```bash
bash codex-log-guard/scripts/codex-log-guard.sh install
```

## Historical totals still show TRACE

The trigger only blocks future inserts. Old rows remain until the user deliberately deletes or rebuilds the log database.

## Codex behaves unexpectedly

Remove the trigger:

```bash
bash scripts/codex-log-guard.sh remove
```

Then restart Codex.

## User wants to reclaim old disk space

Recommend quitting Codex before deleting or rebuilding `logs_2.sqlite*`. Do not delete files automatically unless the user explicitly asks.
