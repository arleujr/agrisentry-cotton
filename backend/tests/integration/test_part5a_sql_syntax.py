from pathlib import Path

from pglast import parse_sql

ROOT = Path(__file__).resolve().parents[3]


def test_part5a_migration_parses() -> None:
    parse_sql(
        (ROOT / "database" / "migrations" / "039_v2_operational_api_education.sql").read_text(
            encoding="utf-8"
        )
    )


def test_part5a_demo_seed_parses() -> None:
    parse_sql(
        (ROOT / "database" / "seeds" / "040_v2_demo_operational_education.sql").read_text(
            encoding="utf-8"
        )
    )
