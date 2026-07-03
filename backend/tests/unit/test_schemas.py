from uuid import uuid4

import pytest
from pydantic import ValidationError

from app.schemas.assessments import (
    AssessmentCreate,
    RequestedCandidate,
    RequestedMixture,
    RequestedMixtureComponent,
)


def test_candidate_requires_exactly_one_reference() -> None:
    candidate = RequestedCandidate(active_ingredient_id=uuid4())
    assert candidate.active_ingredient_id is not None

    with pytest.raises(ValidationError):
        RequestedCandidate(
            active_ingredient_id=uuid4(),
            biological_agent_id=uuid4(),
        )


def test_mixture_requires_two_components() -> None:
    with pytest.raises(ValidationError):
        RequestedMixture(
            components=[
                RequestedMixtureComponent(
                    active_ingredient_id=uuid4()
                )
            ]
        )


def test_assessment_accepts_catalog_application_mode() -> None:
    payload = AssessmentCreate(
        biological_target_id=uuid4(),
        application_mode="POST_EMERGENCE_BROADCAST",
    )
    assert payload.application_mode == "POST_EMERGENCE_BROADCAST"
