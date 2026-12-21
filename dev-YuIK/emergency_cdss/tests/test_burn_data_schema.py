import pytest

from emergency_cdss.burn_data_schema import (
    SchemaValidationError,
    UNVERIFIED_CODE_FIELDS,
    validate_aihub_burn_record,
)


def valid_record(stage="0"):
    return {
        "info": {"folder": "dataset", "device": "0"},
        "patient": {
            "id": "pseudonymous-id",
            "stage": stage,
            "gender": "2",
            "age": "7",
            "underlying_disease": "1&3",
            "burn_area_local": "4",
            "healRange": "0",
            "location": "unverified-code",
        },
        "images": {
            "filename": "image.jpg",
            "path": "stage_0/image.jpg",
            "extension": "jpg",
            "width": "1280",
            "height": "720",
            "depth": "3",
        },
        "annotations": {
            "stage_id": stage,
            "bbox": [[1, 2, 30, 40]],
            "segmentation": [[1, 2, 3, 4]],
        },
    }


def test_stage_zero_is_valid_when_stage_id_matches():
    record = validate_aihub_burn_record(valid_record("0"))

    assert record.patient["stage"] == "0"
    assert record.annotations["stage_id"] == "0"


def test_stage_id_mismatch_is_rejected():
    record = valid_record("0")
    record["annotations"]["stage_id"] = "1"

    with pytest.raises(SchemaValidationError, match="does not match"):
        validate_aihub_burn_record(record)


@pytest.mark.parametrize("disease", ["none", "0", "1&2&9"])
def test_underlying_disease_code_forms_are_supported(disease):
    record = valid_record()
    record["patient"]["underlying_disease"] = disease

    validate_aihub_burn_record(record)


@pytest.mark.parametrize("disease", ["", "1&&2", "none&2", "10"])
def test_invalid_underlying_disease_codes_are_rejected(disease):
    record = valid_record()
    record["patient"]["underlying_disease"] = disease

    with pytest.raises(SchemaValidationError):
        validate_aihub_burn_record(record)


@pytest.mark.parametrize(
    ("field", "value"),
    [
        ("device", "6"),
        ("burn_area_local", "5"),
        ("healRange", "5"),
    ],
)
def test_documented_code_ranges_are_enforced(field, value):
    record = valid_record()
    if field == "device":
        record["info"][field] = value
    else:
        record["patient"][field] = value

    with pytest.raises(SchemaValidationError, match=field):
        validate_aihub_burn_record(record)


def test_damaged_location_table_is_marked_not_guessed():
    assert UNVERIFIED_CODE_FIELDS["patient.location"] == "TODO_VERIFY_WITH_OFFICIAL_SCHEMA"
    validate_aihub_burn_record(valid_record())


def test_invalid_image_dimensions_are_rejected():
    record = valid_record()
    record["images"]["width"] = "0"

    with pytest.raises(SchemaValidationError, match="width"):
        validate_aihub_burn_record(record)
