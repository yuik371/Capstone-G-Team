"""Validation helpers for AI-Hub Burn Image and Clinical Data v1.0 records.

The source PDF has damaged or omitted parts of some code tables. Fields with
incomplete code tables are deliberately preserved, not guessed.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Mapping


STAGE_CODES = frozenset({"0", "1", "2", "3", "4"})
DEVICE_CODES = frozenset({"0", "1", "2", "3", "4", "5"})
BURN_AREA_LOCAL_CODES = frozenset({"0", "1", "2", "3", "4"})
HEAL_RANGE_CODES = frozenset({"0", "1", "2", "3", "4"})
UNDERLYING_DISEASE_CODES = frozenset(str(code) for code in range(10))
UNVERIFIED_CODE_FIELDS = {
    "patient.location": "TODO_VERIFY_WITH_OFFICIAL_SCHEMA",
}


class SchemaValidationError(ValueError):
    """Raised when an AI-Hub record contradicts the documented schema."""


def _code(value: Any, field: str, allowed: frozenset[str]) -> str:
    if value is None:
        raise SchemaValidationError(f"{field} is required")
    normalized = str(value)
    if normalized not in allowed:
        raise SchemaValidationError(f"{field} has unsupported code {normalized!r}")
    return normalized


def _required_object(record: Mapping[str, Any], key: str) -> Mapping[str, Any]:
    value = record.get(key)
    if not isinstance(value, Mapping):
        raise SchemaValidationError(f"{key} must be an object")
    return value


@dataclass(frozen=True)
class AIHubBurnRecord:
    info: Mapping[str, Any]
    patient: Mapping[str, Any]
    images: Mapping[str, Any] | list[Mapping[str, Any]]
    annotations: Mapping[str, Any] | list[Mapping[str, Any]]

    @classmethod
    def from_mapping(cls, record: Mapping[str, Any]) -> "AIHubBurnRecord":
        if not isinstance(record, Mapping):
            raise SchemaValidationError("record must be an object")
        info = _required_object(record, "info")
        patient = _required_object(record, "patient")
        images = record.get("images")
        annotations = record.get("annotations")
        if not isinstance(images, (Mapping, list)) or not images:
            raise SchemaValidationError("images must be a non-empty object or list")
        if not isinstance(annotations, (Mapping, list)) or not annotations:
            raise SchemaValidationError(
                "annotations must be a non-empty object or list"
            )
        image_items = [images] if isinstance(images, Mapping) else images
        annotation_items = (
            [annotations] if isinstance(annotations, Mapping) else annotations
        )
        if not all(isinstance(item, Mapping) for item in image_items):
            raise SchemaValidationError("each images entry must be an object")
        if not all(isinstance(item, Mapping) for item in annotation_items):
            raise SchemaValidationError("each annotations entry must be an object")

        _nonempty_string(info.get("folder"), "info.folder")
        for field in ("segmentation", "time_series", "dicom"):
            if info.get(field) is not None:
                _code(info[field], f"info.{field}", frozenset({"0", "1"}))
        if info.get("device") is not None:
            _code(info["device"], "info.device", DEVICE_CODES)
        _nonempty_string(patient.get("id"), "patient.id")
        stage = _code(patient.get("stage"), "patient.stage", STAGE_CODES)
        _code(patient.get("gender"), "patient.gender", frozenset({"0", "1", "2"}))
        _code(
            patient.get("age"),
            "patient.age",
            frozenset(str(code) for code in range(10)),
        )
        disease = patient.get("underlying_disease")
        if disease is not None:
            _validate_underlying_disease(disease)
        if patient.get("burn_area_local") is not None:
            _code(
                patient["burn_area_local"],
                "patient.burn_area_local",
                BURN_AREA_LOCAL_CODES,
            )
        if patient.get("healRange") is not None:
            _code(patient["healRange"], "patient.healRange", HEAL_RANGE_CODES)
        for index, annotation in enumerate(annotation_items):
            annotation_stage = _annotation_stage(annotation)
            if annotation_stage is None:
                raise SchemaValidationError(
                    f"annotations[{index}].stage_id is required"
                )
            # PDF v1.0 maps patient.stage and annotations.stage_id to the same
            # five burn classes, including stage '0' (first-degree burn).
            if annotation_stage != stage:
                raise SchemaValidationError(
                    f"annotations[{index}].stage_id {annotation_stage!r} "
                    f"does not match patient.stage {stage!r}"
                )
            if "bbox" in annotation and not isinstance(annotation["bbox"], list):
                raise SchemaValidationError(f"annotations[{index}].bbox must be a list")
            if "segmentation" in annotation and not isinstance(
                annotation["segmentation"], list
            ):
                raise SchemaValidationError(
                    f"annotations[{index}].segmentation must be a list"
                )
        for index, image in enumerate(image_items):
            for key in ("filename", "path", "extension"):
                _nonempty_string(image.get(key), f"images[{index}].{key}")
            for key in ("width", "height", "depth"):
                value = image.get(key)
                try:
                    if int(value) <= 0:
                        raise ValueError
                except (TypeError, ValueError, OverflowError) as exc:
                    raise SchemaValidationError(
                        f"images[{index}].{key} must be a positive integer"
                    ) from exc
        return cls(info, patient, images, annotations)


def _validate_underlying_disease(value: Any) -> None:
    if not isinstance(value, str):
        raise SchemaValidationError("patient.underlying_disease must be a string")
    if value == "none":
        return
    codes = value.split("&")
    if "none" in codes:
        raise SchemaValidationError(
            "patient.underlying_disease 'none' cannot be combined with other codes"
        )
    if any(not code for code in codes):
        raise SchemaValidationError(
            "patient.underlying_disease contains an empty '&'-separated code"
        )
    invalid = [code for code in codes if code not in UNDERLYING_DISEASE_CODES]
    if invalid:
        raise SchemaValidationError(
            f"patient.underlying_disease has unsupported code(s): {', '.join(invalid)}"
        )


def _nonempty_string(value: Any, field: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise SchemaValidationError(f"{field} must be a non-empty string")
    return value


def _annotation_stage(annotation: Mapping[str, Any]) -> str | None:
    value = annotation.get("stage_id")
    # Some exports wrap this field as an object; only known value keys are
    # interpreted. Other annotation keys remain untouched for schema review.
    if isinstance(value, Mapping):
        for key in ("code", "value", "stage"):
            if key in value:
                value = value[key]
                break
        else:
            raise SchemaValidationError(
                "annotations.stage_id object needs code/value/stage; "
                "verify against the official schema"
            )
    return _code(value, "annotations.stage_id", STAGE_CODES) if value is not None else None


def validate_aihub_burn_record(record: Mapping[str, Any]) -> AIHubBurnRecord:
    """Validate a record and return a typed wrapper without altering source data."""

    return AIHubBurnRecord.from_mapping(record)


__all__ = [
    "AIHubBurnRecord",
    "SchemaValidationError",
    "validate_aihub_burn_record",
]
