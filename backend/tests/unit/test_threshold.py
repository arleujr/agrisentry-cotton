from app.decision.checks.threshold import action_threshold
from app.decision.models import CheckStatus


def test_gte_threshold_is_reached() -> None:
    result = action_threshold(
        {
            "operator": "GTE",
            "threshold_value": 10,
            "threshold_value_upper": None,
            "minimum_samples": 5,
            "numeric_value": 12,
            "integer_value": None,
            "boolean_value": None,
            "ordinal_value": None,
            "sample_count": 8,
        }
    )
    assert result.status == CheckStatus.PASSED


def test_insufficient_sample_count_is_unknown() -> None:
    result = action_threshold(
        {
            "operator": "GTE",
            "threshold_value": 10,
            "threshold_value_upper": None,
            "minimum_samples": 5,
            "numeric_value": 12,
            "integer_value": None,
            "boolean_value": None,
            "ordinal_value": None,
            "sample_count": 2,
        }
    )
    assert result.status == CheckStatus.UNKNOWN
