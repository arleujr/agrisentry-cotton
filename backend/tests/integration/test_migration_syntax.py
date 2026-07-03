from pathlib import Path

from pglast import parse_sql


def test_part4b_migration_parses() -> None:
    migration = (
        Path(__file__).resolve().parents[3]
        / "database"
        / "migrations"
        / "038_v2_worker_claim_and_outbox_functions.sql"
    )
    parse_sql(migration.read_text(encoding="utf-8"))
