from __future__ import annotations

from collections.abc import Mapping

SUPPORTED_LOCALES = ("pt-BR", "en")


def choose_text(
    value: Mapping[str, str] | None,
    *,
    locale: str,
    fallback: str = "",
) -> str:
    if not value:
        return fallback

    normalized = locale if locale in SUPPORTED_LOCALES else "pt-BR"
    return (
        value.get(normalized)
        or value.get("pt-BR")
        or value.get("en")
        or next(iter(value.values()), fallback)
    )


def bilingual(pt_br: str, en: str) -> dict[str, str]:
    return {"pt-BR": pt_br, "en": en}
