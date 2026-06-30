#!/usr/bin/env bash
set -euo pipefail

DB="${CODEX_LOG_DB:-$HOME/.codex/logs_2.sqlite}"
VERIFY_SECONDS="${VERIFY_SECONDS:-15}"
BACKUP_DIR="${BACKUP_DIR:-$(dirname "$DB")}"
TRIGGER_NAME="block_noisy_logs"

usage() {
  cat <<'USAGE'
Codex Log Guard

Usage:
  codex-log-guard.sh status
  codex-log-guard.sh install
  codex-log-guard.sh verify
  codex-log-guard.sh remove

Environment:
  CODEX_LOG_DB      Override database path. Default: ~/.codex/logs_2.sqlite
  VERIFY_SECONDS    Seconds to watch during verify. Default: 15
  BACKUP_DIR        Directory for backups. Default: database directory
USAGE
}

need_sqlite3() {
  if ! command -v sqlite3 >/dev/null 2>&1; then
    echo "Error: sqlite3 not found." >&2
    exit 1
  fi
}

need_db() {
  if [[ ! -f "$DB" ]]; then
    echo "Error: database not found: $DB" >&2
    exit 1
  fi
}

db_sidecar() {
  local suffix="$1"
  printf '%s%s' "$DB" "$suffix"
}

print_sizes() {
  echo "Files:"
  for file in "$DB" "$(db_sidecar -wal)" "$(db_sidecar -shm)"; do
    if [[ -e "$file" ]]; then
      ls -lh "$file" | awk '{print "  " $9 "  " $5}'
    else
      echo "  $file  missing"
    fi
  done
}

trigger_status() {
  sqlite3 "$DB" "SELECT name FROM sqlite_master WHERE type='trigger' AND name='$TRIGGER_NAME';"
}

level_counts() {
  sqlite3 "$DB" "
SELECT level, COUNT(*)
FROM logs
GROUP BY level
ORDER BY COUNT(*) DESC;
"
}

recent_counts() {
  local seconds="${1:-300}"
  sqlite3 "$DB" "
SELECT level, COUNT(*)
FROM logs
WHERE ts >= strftime('%s','now')-$seconds
GROUP BY level
ORDER BY COUNT(*) DESC;
"
}

status() {
  need_sqlite3
  need_db
  print_sizes
  echo
  echo "Trigger:"
  if [[ "$(trigger_status)" == "$TRIGGER_NAME" ]]; then
    echo "  installed"
  else
    echo "  not installed"
  fi
  echo
  echo "All-time level counts:"
  level_counts | sed 's/^/  /'
  echo
  echo "Recent 5-minute level counts:"
  recent_counts 300 | sed 's/^/  /'
}

backup() {
  local stamp
  stamp="$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$BACKUP_DIR"
  echo "Creating backups in: $BACKUP_DIR"
  for file in "$DB" "$(db_sidecar -wal)" "$(db_sidecar -shm)"; do
    if [[ -f "$file" ]]; then
      cp "$file" "$BACKUP_DIR/$(basename "$file").bak-$stamp"
      echo "  backed up $(basename "$file")"
    fi
  done
}

install_trigger() {
  need_sqlite3
  need_db
  backup
  sqlite3 "$DB" "
CREATE TRIGGER IF NOT EXISTS $TRIGGER_NAME
BEFORE INSERT ON logs
WHEN NEW.level IN ('TRACE', 'DEBUG', 'INFO')
BEGIN
  SELECT RAISE(IGNORE);
END;
"
  echo "Installed trigger: $TRIGGER_NAME"
  echo "Blocked levels: TRACE, DEBUG, INFO"
  echo "Preserved levels: WARN, ERROR"
}

remove_trigger() {
  need_sqlite3
  need_db
  backup
  sqlite3 "$DB" "DROP TRIGGER IF EXISTS $TRIGGER_NAME;"
  echo "Removed trigger: $TRIGGER_NAME"
}

count_sql() {
  sqlite3 "$DB" "$1"
}

file_size() {
  local file="$1"
  if [[ -e "$file" ]]; then
    stat -f '%z' "$file" 2>/dev/null || stat -c '%s' "$file"
  else
    echo 0
  fi
}

verify() {
  need_sqlite3
  need_db
  echo "Verifying for ${VERIFY_SECONDS}s..."

  local before_rows before_low before_warnerr before_wal
  local after_rows after_low after_warnerr after_wal

  before_rows="$(count_sql "SELECT COUNT(*) FROM logs;")"
  before_low="$(count_sql "SELECT COUNT(*) FROM logs WHERE level IN ('TRACE','DEBUG','INFO');")"
  before_warnerr="$(count_sql "SELECT COUNT(*) FROM logs WHERE level IN ('WARN','ERROR');")"
  before_wal="$(file_size "$(db_sidecar -wal)")"

  sleep "$VERIFY_SECONDS"

  after_rows="$(count_sql "SELECT COUNT(*) FROM logs;")"
  after_low="$(count_sql "SELECT COUNT(*) FROM logs WHERE level IN ('TRACE','DEBUG','INFO');")"
  after_warnerr="$(count_sql "SELECT COUNT(*) FROM logs WHERE level IN ('WARN','ERROR');")"
  after_wal="$(file_size "$(db_sidecar -wal)")"

  echo "rows_delta=$((after_rows-before_rows))"
  echo "low_level_delta=$((after_low-before_low))"
  echo "warn_error_delta=$((after_warnerr-before_warnerr))"
  echo "wal_delta=$((after_wal-before_wal))"
  echo
  echo "Recent ${VERIFY_SECONDS}s level counts:"
  recent_counts "$VERIFY_SECONDS" | sed 's/^/  /'
}

main() {
  case "${1:-}" in
    status) status ;;
    install) install_trigger ;;
    verify) verify ;;
    remove) remove_trigger ;;
    -h|--help|help|"") usage ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
}

main "$@"
