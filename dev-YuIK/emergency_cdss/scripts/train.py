"""Train and cross-validate an AI-Hub five-stage burn classifier.

Input CSV columns: ``path,stage`` and, when available, ``patient_id`` or
``group_id``. Do not copy restricted AI-Hub images or identifiers outside
their approved environment.
"""

from __future__ import annotations

import argparse
import csv
import json
import random
from pathlib import Path
from typing import Any

import numpy as np
import torch
import torch.nn as nn
from PIL import Image
from sklearn.metrics import (
    accuracy_score,
    confusion_matrix,
    f1_score,
    precision_score,
    roc_auc_score,
)
from sklearn.model_selection import GroupKFold, StratifiedKFold
from torch.utils.data import DataLoader, Dataset
from torchvision import transforms

from emergency_cdss.burn_severity_service import STAGE_CLASSES, _make_model


class BurnManifestDataset(Dataset):
    def __init__(
        self,
        rows: list[dict[str, str]],
        transform: transforms.Compose,
    ) -> None:
        self.rows = rows
        self.transform = transform

    def __len__(self) -> int:
        return len(self.rows)

    def __getitem__(self, index: int) -> tuple[torch.Tensor, int]:
        row = self.rows[index]
        with Image.open(row["path"]) as image_file:
            if image_file.format not in {"JPEG", "PNG"}:
                raise ValueError(f"Unsupported image format: {row['path']}")
            if image_file.width < 300 or image_file.height < 300:
                raise ValueError(f"Image is smaller than 300x300: {row['path']}")
            image = image_file.convert("RGB")
        return self.transform(image), int(row["stage"])


def expected_calibration_error(
    probabilities: np.ndarray,
    targets: np.ndarray,
    bins: int = 15,
) -> float:
    confidences = probabilities.max(axis=1)
    predictions = probabilities.argmax(axis=1)
    errors = 0.0
    for bin_index, lower in enumerate(np.linspace(0.0, 1.0, bins, endpoint=False)):
        upper = lower + 1.0 / bins
        upper_match = confidences <= upper if bin_index == bins - 1 else confidences < upper
        selected = (confidences >= lower) & upper_match
        if selected.any():
            accuracy = float((predictions[selected] == targets[selected]).mean())
            confidence = float(confidences[selected].mean())
            errors += float(selected.mean()) * abs(accuracy - confidence)
    return errors


def calculate_metrics(targets: np.ndarray, probabilities: np.ndarray) -> dict[str, Any]:
    predictions = probabilities.argmax(axis=1)
    matrix = confusion_matrix(targets, predictions, labels=range(len(STAGE_CLASSES)))
    per_class_sensitivity = np.divide(
        matrix.diagonal(),
        matrix.sum(axis=1),
        out=np.zeros(len(STAGE_CLASSES), dtype=float),
        where=matrix.sum(axis=1) != 0,
    )
    per_class_specificity = []
    for index in range(len(STAGE_CLASSES)):
        true_negative = matrix.sum() - matrix[index, :].sum() - matrix[:, index].sum() + matrix[index, index]
        false_positive = matrix[:, index].sum() - matrix[index, index]
        denominator = true_negative + false_positive
        per_class_specificity.append(
            float(true_negative / denominator) if denominator else 0.0
        )
    try:
        auc = float(
            roc_auc_score(
                targets,
                probabilities,
                labels=range(len(STAGE_CLASSES)),
                multi_class="ovr",
                average="macro",
            )
        )
    except ValueError:
        auc = None
    return {
        "accuracy": float(accuracy_score(targets, predictions)),
        "sensitivity_macro": float(per_class_sensitivity.mean()),
        "specificity_macro": float(np.mean(per_class_specificity)),
        "precision_macro": float(
            precision_score(
                targets,
                predictions,
                labels=range(len(STAGE_CLASSES)),
                average="macro",
                zero_division=0,
            )
        ),
        "macro_f1": float(
            f1_score(
                targets,
                predictions,
                labels=range(len(STAGE_CLASSES)),
                average="macro",
                zero_division=0,
            )
        ),
        "auroc_ovr_macro": auc,
        "ece_15_bins": expected_calibration_error(probabilities, targets),
        "per_class_sensitivity": {
            stage: float(per_class_sensitivity[index])
            for index, stage in enumerate(STAGE_CLASSES)
        },
        "per_class_specificity": {
            stage: per_class_specificity[index]
            for index, stage in enumerate(STAGE_CLASSES)
        },
        "confusion_matrix": matrix.tolist(),
    }


def _mean_metric(results: list[dict[str, Any]], metric: str) -> float | None:
    values = [
        result["metrics"][metric]
        for result in results
        if result["metrics"][metric] is not None
    ]
    return float(np.mean(values)) if values else None


def read_manifest(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as file:
        reader = csv.DictReader(file)
        if not {"path", "stage"}.issubset(reader.fieldnames or []):
            raise ValueError("Manifest must contain path and stage columns")
        rows = []
        for line, row in enumerate(reader, start=2):
            stage = str(row["stage"]).strip()
            image_path = Path(row["path"])
            if stage not in STAGE_CLASSES:
                raise ValueError(f"Invalid stage {stage!r} at CSV line {line}")
            if not image_path.is_file():
                raise FileNotFoundError(f"Image not found at CSV line {line}: {image_path}")
            group = (row.get("patient_id") or row.get("group_id") or "").strip()
            rows.append(
                {
                    "path": str(image_path.resolve()),
                    "stage": stage,
                    "group": group,
                }
            )
    if len(rows) < 2:
        raise ValueError("Manifest needs at least two images")
    return rows


def _autocast(device: torch.device, enabled: bool):
    return torch.autocast(
        device_type=device.type,
        dtype=torch.float16 if device.type == "cuda" else torch.bfloat16,
        enabled=enabled,
    )


def _predict(
    model: nn.Module,
    loader: DataLoader,
    device: torch.device,
    amp: bool,
) -> tuple[np.ndarray, np.ndarray]:
    all_targets: list[int] = []
    all_probabilities: list[np.ndarray] = []
    model.eval()
    with torch.no_grad():
        for images, labels in loader:
            images = images.to(device, non_blocking=True)
            with _autocast(device, amp):
                logits = model(images)
            all_targets.extend(labels.numpy().tolist())
            all_probabilities.extend(torch.softmax(logits.float(), dim=1).cpu().numpy())
    return np.asarray(all_targets), np.asarray(all_probabilities)


def train_fold(
    rows: list[dict[str, str]],
    train_indices: np.ndarray,
    valid_indices: np.ndarray,
    args: argparse.Namespace,
    device: torch.device,
    fold: int,
) -> dict[str, Any]:
    transform = transforms.Compose(
        [
            transforms.Resize((384, 384)),
            transforms.RandomHorizontalFlip(),
            transforms.ToTensor(),
            transforms.Normalize((0.485, 0.456, 0.406), (0.229, 0.224, 0.225)),
        ]
    )
    eval_transform = transforms.Compose(
        [
            transforms.Resize((384, 384)),
            transforms.ToTensor(),
            transforms.Normalize((0.485, 0.456, 0.406), (0.229, 0.224, 0.225)),
        ]
    )
    train_rows = [rows[index] for index in train_indices]
    valid_rows = [rows[index] for index in valid_indices]
    loader_options = {
        "batch_size": args.batch_size,
        "num_workers": args.num_workers,
        "pin_memory": device.type == "cuda",
    }
    train_loader = DataLoader(
        BurnManifestDataset(train_rows, transform),
        shuffle=True,
        **loader_options,
    )
    valid_loader = DataLoader(
        BurnManifestDataset(valid_rows, eval_transform),
        shuffle=False,
        **loader_options,
    )
    model = _make_model().to(device)
    criterion = nn.CrossEntropyLoss()
    optimizer = torch.optim.AdamW(
        model.parameters(), lr=args.learning_rate, weight_decay=args.weight_decay
    )
    scaler = torch.amp.GradScaler("cuda", enabled=args.amp and device.type == "cuda")
    best_f1 = -1.0
    best_metrics: dict[str, Any] | None = None
    checkpoint_path = args.output_dir / f"burn_efficientnet_v2_s_fold_{fold}.pt"
    for epoch in range(1, args.epochs + 1):
        model.train()
        for images, labels in train_loader:
            images = images.to(device, non_blocking=True)
            labels = labels.to(device, non_blocking=True)
            optimizer.zero_grad(set_to_none=True)
            with _autocast(device, args.amp):
                loss = criterion(model(images), labels)
            scaler.scale(loss).backward()
            scaler.step(optimizer)
            scaler.update()

        targets, probabilities = _predict(model, valid_loader, device, args.amp)
        metrics = calculate_metrics(targets, probabilities)
        print(
            f"fold={fold} epoch={epoch}/{args.epochs} "
            f"val_macro_f1={metrics['macro_f1']:.4f} "
            f"val_auroc_ovr_macro={metrics['auroc_ovr_macro']}"
        )
        if metrics["macro_f1"] > best_f1:
            best_f1 = metrics["macro_f1"]
            best_metrics = metrics
            torch.save(
                {
                    "model_name": "efficientnet_v2_s",
                    "model_state_dict": model.state_dict(),
                    "classes": list(STAGE_CLASSES),
                    "input_size": 384,
                    "fold": fold,
                    "epoch": epoch,
                    "validation_metrics": metrics,
                    "amp": args.amp,
                    "seed": args.seed,
                    "split_strategy": args.split_strategy,
                    "framework": f"torch-{torch.__version__}",
                },
                checkpoint_path,
            )
    if best_metrics is None:
        raise RuntimeError(f"No validation metrics produced for fold {fold}")
    return {"fold": fold, "checkpoint": str(checkpoint_path), "metrics": best_metrics}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--folds", type=int, default=5)
    parser.add_argument("--epochs", type=int, default=10)
    parser.add_argument("--batch-size", type=int, default=8)
    parser.add_argument("--num-workers", type=int, default=0)
    parser.add_argument("--learning-rate", type=float, default=1e-4)
    parser.add_argument("--weight-decay", type=float, default=1e-4)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--amp", action=argparse.BooleanOptionalAction, default=True)
    args = parser.parse_args()
    if args.folds < 2 or args.epochs < 1 or args.batch_size < 1 or args.num_workers < 0:
        raise SystemExit("folds must be >=2; epochs/batch-size positive; workers non-negative")
    random.seed(args.seed)
    np.random.seed(args.seed)
    torch.manual_seed(args.seed)

    rows = read_manifest(args.manifest)
    labels = np.asarray([int(row["stage"]) for row in rows])
    groups = np.asarray([row["group"] for row in rows])
    if np.any(groups != "") and not np.all(groups != ""):
        raise ValueError(
            "Group IDs must be present for every manifest row or omitted for every row"
        )
    use_groups = bool(np.all(groups != ""))
    if use_groups:
        splitter = GroupKFold(n_splits=args.folds)
        splits = splitter.split(np.zeros(len(rows)), labels, groups)
        args.split_strategy = "GroupKFold(patient_id/group_id)"
    else:
        splitter = StratifiedKFold(
            n_splits=args.folds, shuffle=True, random_state=args.seed
        )
        splits = splitter.split(np.zeros(len(rows)), labels)
        args.split_strategy = "StratifiedKFold(no group identifiers available)"
    args.output_dir.mkdir(parents=True, exist_ok=True)
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    results = [
        train_fold(rows, train_indices, valid_indices, args, device, fold)
        for fold, (train_indices, valid_indices) in enumerate(splits, start=1)
    ]
    summary = {
        "model": "EfficientNetV2-Small",
        "stage_mapping": {
            "0": "1st-degree",
            "1": "2nd-degree superficial",
            "2": "2nd-degree deep",
            "3": "3rd-degree",
            "4": "4th-degree",
        },
        "split_strategy": args.split_strategy,
        "folds": results,
        "metric_means": {
            metric: _mean_metric(results, metric)
            for metric in (
                "accuracy",
                "sensitivity_macro",
                "specificity_macro",
                "precision_macro",
                "macro_f1",
                "auroc_ovr_macro",
                "ece_15_bins",
            )
        },
    }
    (args.output_dir / "cross_validation_metrics.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(json.dumps(summary["metric_means"], ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
