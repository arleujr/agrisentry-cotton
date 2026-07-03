#!/usr/bin/env bash
set -Eeuo pipefail

MIGRATION_DIR="${MIGRATION_DIR:-/workspace/database/migrations}"

psql_cmd=(
  psql
  --set ON_ERROR_STOP=1
  --no-psqlrc
)

sql_scalar() {
  "${psql_cmd[@]}" --tuples-only --no-align --command "$1" | tr -d '[:space:]'
}

wait_for_database() {
  for _ in $(seq 1 60); do
    if pg_isready --quiet; then
      return 0
    fi
    sleep 2
  done
  echo "PostgreSQL did not become ready." >&2
  return 1
}

apply_file() {
  local file="$1"
  echo "Applying $(basename "$file")..."
  "${psql_cmd[@]}" --file "$file"
}

wait_for_database

base_exists="$(sql_scalar "SELECT (to_regclass('mipd.users') IS NOT NULL)::text;")"
if [[ "$base_exists" != "true" && "$base_exists" != "t" ]]; then
  apply_file "$MIGRATION_DIR/001_mipd_algodao_schema.sql"
else
  echo "Skipping 001: base schema already exists."
fi

for file in "$MIGRATION_DIR"/*.sql; do
  name="$(basename "$file")"
  version="${name%.sql}"

  if [[ "$version" == "001_mipd_algodao_schema" ]]; then
    continue
  fi

  ledger_exists="$(sql_scalar "SELECT (to_regclass('audit.schema_migrations') IS NOT NULL)::text;")"
  if [[ "$ledger_exists" == "true" || "$ledger_exists" == "t" ]]; then
    applied="$(sql_scalar "SELECT EXISTS (SELECT 1 FROM audit.schema_migrations WHERE version = '$version')::text;")"
    if [[ "$applied" == "true" || "$applied" == "t" ]]; then
      echo "Skipping $name: already applied."
      continue
    fi
  fi

  apply_file "$file"

  if [[ "$version" == "010_v2_foundation_extensions_schemas" ]]; then
    "${psql_cmd[@]}" --command "
      INSERT INTO audit.schema_migrations (version, description)
      VALUES (
        '001_mipd_algodao_schema',
        'Initial MIPD-Algodao schema'
      )
      ON CONFLICT (version) DO NOTHING;
    "
  fi
done

echo "Database migrations completed."
