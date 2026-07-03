from datetime import UTC, datetime
from uuid import uuid4

import pytest
from pydantic import ValidationError

from app.schemas.crop_cycles import CropCycleCreate
from app.schemas.fields import GeoJSONGeometry
from app.schemas.scouting import (
    ObservationMeasurementCreate,
    ScoutingObservationCreate,
)


def test_geojson_requires_coordinates() -> None:
    with pytest.raises(ValidationError):
        GeoJSONGeometry(type="Polygon", coordinates=[])


def test_active_cycle_requires_cultivar_and_dates() -> None:
    with pytest.raises(ValidationError):
        CropCycleCreate(
            field_id=uuid4(),
            crop_id=uuid4(),
            season_code="2026/27",
            status="ACTIVE",
        )


def test_measurement_requires_exactly_one_value() -> None:
    with pytest.raises(ValidationError):
        ObservationMeasurementCreate(
            monitoring_metric_id=uuid4(),
            numeric_value=1.0,
            integer_value=1,
        )


def test_observation_requires_coordinate_pair() -> None:
    with pytest.raises(ValidationError):
        ScoutingObservationCreate(
            biological_target_id=uuid4(),
            observed_at=datetime.now(UTC),
            longitude=-45.0,
        )
