#!/usr/bin/env bash
set -Eeuo pipefail

SEED_FILE="${SEED_FILE:-/workspace/database/seeds/040_v2_demo_operational_education.sql}"
psql_cmd=(psql --set ON_ERROR_STOP=1 --no-psqlrc)

ready="$("${psql_cmd[@]}" --tuples-only --no-align --command "
  SELECT EXISTS (
    SELECT 1
    FROM audit.schema_migrations
    WHERE version = '041_v2_mipd_schema_permissions'
  )::text;
" | tr -d '[:space:]')"

if [[ "$ready" != "true" && "$ready" != "t" ]]; then
  echo "Migration 041 must be applied before the demo seed." >&2
  exit 1
fi

already_seeded="$("${psql_cmd[@]}" --tuples-only --no-align --command "
  SELECT EXISTS (
    SELECT 1 FROM mipd.organizations WHERE slug = 'agrisentry-demo'
  )::text;
" | tr -d '[:space:]')"

if [[ "$already_seeded" == "true" || "$already_seeded" == "t" ]]; then
  echo "Demonstration seed already present; skipping."
  exit 0
fi

"${psql_cmd[@]}" --file "$SEED_FILE"
echo "Demonstration seed completed."
