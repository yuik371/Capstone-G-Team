"""Secure image quality gate and EfficientNetV2-S burn severity inference."""

from __future__ import annotations

import logging
import os
import io
import pickle
from pathlib import Path
from typing import Any, Mapping

import torch
import torch.nn as nn
from PIL import Image, UnidentifiedImageError
from torchvision import models, transforms

logger = logging.getLogger(__name__)

STAGE_CLASSES = ("0", "1", "2", "3", "4")
CLASS_NAMES = {
    "0": "1도",
    "1": "2도 superficial",
    "2": "2도 deep",
    "3": "3도",
    "4": "4도",
}
ALLOWED_MIME_FORMATS = {
    "image/jpeg": "JPEG",
    "image/png": "PNG",
}
MIN_IMAGE_WIDTH = 300
MIN_IMAGE_HEIGHT = 300
MAX_IMAGE_BYTES = 10 * 1024 * 1024


class ImageQualityError(ValueError):
    """Raised when an image is invalid or unsuitable for inference."""


def validate_image(
    image_bytes: bytes,
    declared_mime: str | None = None,
) -> Image.Image:
    """Validate content length, MIME, decodability, and minimum dimensions."""

    if not image_bytes:
        raise ImageQualityError("입력 이미지가 비어 있습니다.")
    if len(image_bytes) > MAX_IMAGE_BYTES:
        raise ImageQualityError("이미지 크기는 10MB 이하여야 합니다.")
    try:
        with Image.open(io.BytesIO(image_bytes)) as source:
            detected_mime = Image.MIME.get(source.format or "")
            if source.format not in ALLOWED_MIME_FORMATS.values():
                raise ImageQualityError("JPEG 또는 PNG 이미지만 지원합니다.")
            if declared_mime and declared_mime.lower() != detected_mime:
                raise ImageQualityError("요청 MIME과 이미지 형식이 일치하지 않습니다.")
            if source.width < MIN_IMAGE_WIDTH or source.height < MIN_IMAGE_HEIGHT:
                raise ImageQualityError("이미지 해상도는 최소 300x300 픽셀이어야 합니다.")
            source.verify()
        with Image.open(io.BytesIO(image_bytes)) as source:
            return source.convert("RGB")
    except ImageQualityError:
        raise
    except (OSError, UnidentifiedImageError, ValueError) as exc:
        raise ImageQualityError("이미지 파일을 읽을 수 없습니다.") from exc


def _make_model(num_classes: int = len(STAGE_CLASSES)) -> nn.Module:
    model = models.efficientnet_v2_s(weights=None)
    input_features = model.classifier[1].in_features
    model.classifier[1] = nn.Linear(input_features, num_classes)
    return model


class BurnSeverityService:
    """Load a trusted weights-only checkpoint and serve five-class inference."""

    def __init__(
        self,
        weights_path: str | Path,
        *,
        device: str | torch.device | None = None,
    ) -> None:
        self.weights_path = Path(weights_path)
        self.device = torch.device(
            device or ("cuda" if torch.cuda.is_available() else "cpu")
        )
        self.model = _make_model()
        self.class_names = STAGE_CLASSES
        self.transform = transforms.Compose(
            [
                transforms.Resize((384, 384)),
                transforms.ToTensor(),
                transforms.Normalize(
                    mean=(0.485, 0.456, 0.406),
                    std=(0.229, 0.224, 0.225),
                ),
            ]
        )
        self._load_weights()
        self.model.to(self.device)
        self.model.eval()

    def _load_weights(self) -> None:
        if not self.weights_path.is_file():
            raise FileNotFoundError(f"Burn model weights not found: {self.weights_path}")
        try:
            checkpoint = torch.load(
                self.weights_path,
                map_location="cpu",
                weights_only=True,
            )
        except TypeError as exc:
            raise RuntimeError(
                "This PyTorch version does not support safe weights_only loading; "
                "upgrade PyTorch before loading model weights."
            ) from exc
        except (
            OSError,
            RuntimeError,
            ValueError,
            EOFError,
            pickle.UnpicklingError,
        ) as exc:
            raise RuntimeError(f"Could not safely load model weights: {exc}") from exc

        if not isinstance(checkpoint, Mapping):
            raise ValueError("Checkpoint must contain a state_dict mapping")
        checkpoint_task = checkpoint.get("task")
        if checkpoint_task not in (None, "aihub_5stage"):
            raise ValueError(
                f"Checkpoint task {checkpoint_task!r} is not an AI-Hub five-stage model"
            )
        state_dict: Any = checkpoint.get("model_state_dict", checkpoint)
        if not isinstance(state_dict, Mapping):
            raise ValueError("Checkpoint model_state_dict must be a mapping")
        raw_classes = checkpoint.get("classes", STAGE_CLASSES)
        if not isinstance(raw_classes, (list, tuple)):
            logger.warning("Invalid class metadata; falling back to stages 0-4")
            raw_classes = STAGE_CLASSES
        normalized_classes = tuple(str(name) for name in raw_classes)
        if (
            len(normalized_classes) != len(STAGE_CLASSES)
            or set(normalized_classes) != set(STAGE_CLASSES)
        ):
            logger.warning(
                "Unregistered burn class metadata %r; falling back to stages 0-4",
                normalized_classes,
            )
            normalized_classes = STAGE_CLASSES
        self.class_names = normalized_classes
        try:
            self.model.load_state_dict(state_dict, strict=True)
        except (RuntimeError, TypeError) as exc:
            raise ValueError("Checkpoint weights do not match EfficientNetV2-S") from exc

    def predict(
        self,
        image_bytes: bytes,
        declared_mime: str | None = None,
    ) -> dict[str, Any]:
        image = validate_image(image_bytes, declared_mime)
        tensor = self.transform(image).unsqueeze(0).to(self.device)
        with torch.no_grad():
            logits = self.model(tensor)
            probabilities = torch.softmax(logits, dim=1)[0].cpu()
        class_index = int(probabilities.argmax().item())
        stage = self.class_names[class_index]
        if stage not in STAGE_CLASSES:
            logger.warning("Model produced unregistered class %r; using stage 0", stage)
            stage = "0"
        return {
            "stage": int(stage),
            "class_name": CLASS_NAMES[stage],
            "confidence": float(probabilities[class_index].item()),
            "probabilities": {
                name: float(probabilities[index].item())
                for index, name in enumerate(self.class_names)
                if name in STAGE_CLASSES
            },
        }


def create_service_from_environment() -> BurnSeverityService:
    weights_path = os.environ.get(
        "BURN_SEVERITY_WEIGHTS",
        str(Path(__file__).resolve().parent / "weights" / "burn_efficientnet_v2_s.pt"),
    )
    return BurnSeverityService(weights_path)


__all__ = [
    "BurnSeverityService",
    "ImageQualityError",
    "validate_image",
]
