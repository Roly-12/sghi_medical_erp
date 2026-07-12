#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BACKUP_FILE=${1:-}
DB_NAME=${DB_NAME:-${POSTGRES_DB:-sghi_db}}
DB_HOST=${DB_HOST:-${POSTGRES_HOST:-localhost}}
DB_PORT=${DB_PORT:-${POSTGRES_PORT:-5432}}
DB_USER=${DB_USER:-${POSTGRES_USER:-postgres}}
DB_PASSWORD=${DB_PASSWORD:-${POSTGRES_PASSWORD:-postgres}}

if [[ -z "$BACKUP_FILE" ]]; then
  echo "Usage: bash scripts/restore_postgres.sh <backup-file>" >&2
  exit 1
fi

if [[ "${2:-}" == "--dry-run" ]]; then
  echo "Dry run: would restore $BACKUP_FILE into $DB_NAME on $DB_HOST:$DB_PORT"
  exit 0
fi

if ! command -v psql >/dev/null 2>&1; then
  echo "psql not found" >&2
  exit 1
fi

export PGPASSWORD="$DB_PASSWORD"
if [[ "$BACKUP_FILE" == *.gz ]]; then
  gunzip -c "$BACKUP_FILE" | psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME"
else
  psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -f "$BACKUP_FILE"
fi

echo "Restore completed from $BACKUP_FILE"
