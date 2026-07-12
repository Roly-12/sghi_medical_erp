#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BACKUP_DIR=${BACKUP_DIR:-$ROOT_DIR/backups/postgres}
TS=$(date +%Y%m%d_%H%M%S)
DB_NAME=${DB_NAME:-${POSTGRES_DB:-sghi_db}}
DB_HOST=${DB_HOST:-${POSTGRES_HOST:-localhost}}
DB_PORT=${DB_PORT:-${POSTGRES_PORT:-5432}}
DB_USER=${DB_USER:-${POSTGRES_USER:-postgres}}
DB_PASSWORD=${DB_PASSWORD:-${POSTGRES_PASSWORD:-postgres}}

mkdir -p "$BACKUP_DIR"

if [[ "${1:-}" == "--dry-run" ]]; then
  echo "Dry run: would back up $DB_NAME from $DB_HOST:$DB_PORT to $BACKUP_DIR/${DB_NAME}_${TS}.sql.gz"
  exit 0
fi

if ! command -v pg_dump >/dev/null 2>&1; then
  echo "pg_dump not found" >&2
  exit 1
fi

export PGPASSWORD="$DB_PASSWORD"
pg_dump -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" | gzip > "$BACKUP_DIR/${DB_NAME}_${TS}.sql.gz"
echo "Backup created: $BACKUP_DIR/${DB_NAME}_${TS}.sql.gz"
