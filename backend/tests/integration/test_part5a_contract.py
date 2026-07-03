from app.main import app


def test_part5a_openapi_paths_are_registered() -> None:
    paths = app.openapi()["paths"]
    expected = {
        "/v2/fields",
        "/v2/fields/{field_id}",
        "/v2/fields/{field_id}/boundary",
        "/v2/crop-cycles",
        "/v2/crop-cycles/{crop_cycle_id}/scouting-sessions",
        "/v2/scouting-sessions/{scouting_session_id}/observations",
        "/v2/education/stage-guide",
        "/v2/education/targets/{target_id}",
        "/v2/catalog/cultivars",
        "/v2/catalog/technology-stacks",
    }
    assert expected.issubset(paths)
