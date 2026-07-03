from app.services.hashing import canonical_json, sha256_json


def test_hash_is_stable_for_key_order() -> None:
    first = {"b": 2, "a": 1}
    second = {"a": 1, "b": 2}

    assert canonical_json(first) == canonical_json(second)
    assert sha256_json(first) == sha256_json(second)


def test_hash_changes_when_payload_changes() -> None:
    assert sha256_json({"value": 1}) != sha256_json({"value": 2})
