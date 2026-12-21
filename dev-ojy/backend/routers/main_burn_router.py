"""Burn severity inference API with optional MongoDB and R2-key linkage."""

from __future__ import annotations

import base64
import binascii
import logging
import sys
from functools import lru_cache
from pathlib import Path
from typing import Any, TYPE_CHECKING

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field
from pymongo.errors import PyMongoError

if TYPE_CHECKING:
    from emergency_cdss.burn_severity_service import BurnSeverityService

AI_MODULE_ROOT = Path(__file__).resolve().parents[3] / "dev-YuIK"
if AI_MODULE_ROOT.is_dir() and str(AI_MODULE_ROOT) not in sys.path:
    sys.path.insert(0, str(AI_MODULE_ROOT))

logger = logging.getLogger(__name__)
router = APIRouter()


class BurnPredictionRequest(BaseModel):
    image_base64: str = Field(min_length=1)
    image_mime: str = "image/jpeg"
    image_key: str = Field(min_length=1, max_length=1024)
    patientid: str | None = None
    emergency_request_id: str | None = None


class BurnPredictionResponse(BaseModel):
    severity: int
    class_name: str
    confidence: float
    probabilities: dict[str, float]
    image_key: str
    notice: str


@lru_cache(maxsize=1)
def _get_service() -> "BurnSeverityService":
    from emergency_cdss.burn_severity_service import create_service_from_environment

    return create_service_from_environment()


@router.post("/ai/burn/predict", response_model=BurnPredictionResponse)
async def predict_burn_severity(
    request: BurnPredictionRequest,
) -> BurnPredictionResponse:
    if not request.patientid and not request.emergency_request_id:
        raise HTTPException(
            status_code=422,
            detail="patientid or emergency_request_id is required for persistence",
        )
    encoded = request.image_base64
    if encoded.startswith("data:"):
        encoded = encoded.partition(",")[2]
    if len(encoded) > 14 * 1024 * 1024:
        raise HTTPException(status_code=413, detail="Encoded image exceeds the size limit")
    try:
        image_bytes = base64.b64decode(encoded, validate=True)
    except (binascii.Error, ValueError) as exc:
        raise HTTPException(status_code=422, detail="image_base64 is invalid") from exc
    try:
        from emergency_cdss.burn_severity_service import ImageQualityError

        result = _get_service().predict(image_bytes, request.image_mime)
    except ImageQualityError as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc
    except (FileNotFoundError, ImportError, RuntimeError, ValueError) as exc:
        logger.exception("Burn severity service is unavailable")
        raise HTTPException(status_code=503, detail="Burn inference is unavailable") from exc

    severity = int(result["stage"])
    try:
        from db.mongo import emergency_request_collection, patients_collection

        if request.patientid:
            update = await patients_collection.update_one(
                {"patientid": request.patientid},
                {
                    "$set": {
                        "severity": severity,
                        "image_key": request.image_key,
                    }
                },
            )
            if update.matched_count == 0:
                raise HTTPException(status_code=404, detail="Patient was not found")
        if request.emergency_request_id:
            update = await emergency_request_collection.update_one(
                {"emergency_request_id": request.emergency_request_id},
                {
                    "$set": {
                        "severity": str(severity),
                        "image_key": request.image_key,
                    }
                },
            )
            if update.matched_count == 0:
                raise HTTPException(
                    status_code=404, detail="Emergency request was not found"
                )
    except HTTPException:
        raise
    except ImportError:
        logger.exception("MongoDB driver or collections are unavailable")
        raise HTTPException(status_code=503, detail="Prediction persistence is unavailable")
    except (PyMongoError, RuntimeError) as exc:
        logger.exception("Could not persist burn severity result")
        raise HTTPException(status_code=503, detail="Could not save prediction") from exc

    response: dict[str, Any] = {
        **result,
        "severity": severity,
        "image_key": request.image_key,
        "notice": "확정 KTAS 등급이 아닌 이송 우선순위 보조 지표",
    }
    return BurnPredictionResponse(**response)
