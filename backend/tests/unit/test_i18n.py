from app.services.i18n import bilingual, choose_text


def test_requested_locale_is_preferred() -> None:
    value = bilingual("Português", "English")
    assert choose_text(value, locale="en") == "English"


def test_portuguese_is_default_fallback() -> None:
    value = {"pt-BR": "Português"}
    assert choose_text(value, locale="fr") == "Português"
