"""Train and cross-validate AI-Hub five-stage or external three-class burns.

AI-Hub manifest columns: ``path,stage``. External manifest columns:
``path,class_name``. Either can include ``patient_id`` or ``group_id``.
Do not copy restricted AI-Hub images or identifiers outside their approved
environment.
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
from emergency_cdss.scripts.prepare_external_burn_manifest import prepare_manifest

EXTERNAL_BURN_CLASSES = ("first_degree", "second_degree", "third_degree")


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
        return self.transform(image), int(row["label"])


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


def calculate_metrics(
    targets: np.ndarray,
    probabilities: np.ndarray,
    class_names: tuple[str, ...],
) -> dict[str, Any]:
    predictions = probabilities.argmax(axis=1)
    matrix = confusion_matrix(targets, predictions, labels=range(len(class_names)))
    per_class_sensitivity = np.divide(
        matrix.diagonal(),
        matrix.sum(axis=1),
        out=np.zeros(len(class_names), dtype=float),
        where=matrix.sum(axis=1) != 0,
    )
    per_class_specificity = []
    for index in range(len(class_names)):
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
                labels=range(len(class_names)),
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
                labels=range(len(class_names)),
                average="macro",
                zero_division=0,
            )
        ),
        "macro_f1": float(
            f1_score(
                targets,
                predictions,
                labels=range(len(class_names)),
                average="macro",
                zero_division=0,
            )
        ),
        "auroc_ovr_macro": auc,
        "ece_15_bins": expected_calibration_error(probabilities, targets),
        "per_class_sensitivity": {
            name: float(per_class_sensitivity[index])
            for index, name in enumerate(class_names)
        },
        "per_class_specificity": {
            name: per_class_specificity[index]
            for index, name in enumerate(class_names)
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


def read_manifest(
    path: Path,
    task: str,
) -> tuple[list[dict[str, str]], tuple[str, ...], bool]:
    if task == "aihub_5stage":
        label_column = "stage"
        class_names = STAGE_CLASSES
    elif task == "external_3class":
        label_column = "class_name"
        class_names = EXTERNAL_BURN_CLASSES
    else:
        raise ValueError(f"Unsupported task: {task}")
    with path.open(newline="", encoding="utf-8-sig") as file:
        reader = csv.DictReader(file)
        if not {"path", label_column}.issubset(reader.fieldnames or []):
            raise ValueError(
                f"Manifest for {task} must contain path and {label_column} columns"
            )
        rows = []
        has_split_column = "split" in (reader.fieldnames or [])
        for line, row in enumerate(reader, start=2):
            label = str(row[label_column]).strip()
            image_path = Path(row["path"])
            if label not in class_names:
                raise ValueError(
                    f"Invalid {label_column} {label!r} at CSV line {line}; "
                    f"expected one of {', '.join(class_names)}"
                )
            if not image_path.is_file():
                raise FileNotFoundError(f"Image not found at CSV line {line}: {image_path}")
            group = (row.get("patient_id") or row.get("group_id") or "").strip()
            split_name = (row.get("split") or "").strip().casefold()
            if split_name == "valid":
                split_name = "val"
            if has_split_column and split_name not in {"train", "val", "test"}:
                raise ValueError(
                    f"Invalid or missing split {split_name!r} at CSV line {line}; "
                    "expected train, val/valid, or test"
                )
            rows.append(
                {
                    "path": str(image_path.resolve()),
                    "label": str(class_names.index(label)),
                    "class_name": label,
                    "group": group,
                    "split": split_name,
                }
            )
    if len(rows) < 2:
        raise ValueError("Manifest needs at least two images")
    paths = [row["path"] for row in rows]
    if len(set(paths)) != len(paths):
        raise ValueError("Manifest contains duplicate image paths")
    return rows, class_names, has_split_column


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
    class_names: tuple[str, ...],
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
    model = _make_model(num_classes=len(class_names)).to(device)
    criterion = nn.CrossEntropyLoss()
    optimizer = torch.optim.AdamW(
        model.parameters(), lr=args.learning_rate, weight_decay=args.weight_decay
    )
    scaler = torch.amp.GradScaler("cuda", enabled=args.amp and device.type == "cuda")
    best_f1 = -1.0
    best_metrics: dict[str, Any] | None = None
    checkpoint_prefix = (
        "burn_efficientnet_v2_s"
        if args.task == "aihub_5stage"
        else "burn_external_3class_efficientnet_v2_s"
    )
    checkpoint_path = args.output_dir / f"{checkpoint_prefix}_fold_{fold}.pt"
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
        metrics = calculate_metrics(targets, probabilities, class_names)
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
                    "model_name": (
                        "efficientnet_v2_s"
                        if args.task == "aihub_5stage"
                        else "efficientnet_v2_s_external_3class"
                    ),
                    "model_state_dict": model.state_dict(),
                    "classes": list(class_names),
                    "task": args.task,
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
    parser.add_argument(
        "--task",
        choices=("aihub_5stage", "external_3class"),
        default="aihub_5stage",
        help="Keep external 3-class burn labels separate from the AI-Hub stage standard.",
    )
    parser.add_argument(
        "--manifest",
        type=Path,
        help="Existing manifest CSV. Alternatively provide --annotations and --data-root.",
    )
    parser.add_argument(
        "--annotations",
        type=Path,
        help="Labeled classes CSV/TSV; used with --data-root to build a manifest automatically.",
    )
    parser.add_argument(
        "--data-root",
        type=Path,
        help="Dataset root containing train, val/valid, and test folders.",
    )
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
    if args.manifest and (args.annotations or args.data_root):
        raise SystemExit("Use --manifest OR --annotations with --data-root, not both")
    if not args.manifest and not (args.annotations and args.data_root):
        raise SystemExit(
            "Provide --manifest, or provide both --annotations and --data-root"
        )
    random.seed(args.seed)
    np.random.seed(args.seed)
    torch.manual_seed(args.seed)

    args.output_dir.mkdir(parents=True, exist_ok=True)
    if not args.manifest:
        args.manifest = args.output_dir / "generated_burn_manifest.csv"
        manifest_counts = prepare_manifest(
            args.annotations,
            None,
            args.manifest,
            data_root=args.data_root,
        )
        print("Generated training manifest:")
        print(json.dumps(manifest_counts, ensure_ascii=False, indent=2))

    rows, class_names, has_fixed_splits = read_manifest(args.manifest, args.task)
    labels = np.asarray([int(row["label"]) for row in rows])
    groups = np.asarray([row["group"] for row in rows])
    if np.any(groups != "") and not np.all(groups != ""):
        raise ValueError(
            "Group IDs must be present for every manifest row or omitted for every row"
        )
    if has_fixed_splits:
        split_values = np.asarray([row["split"] for row in rows])
        available_splits = set(split_values)
        if available_splits != {"train", "val", "test"}:
            raise ValueError(
                "A fixed-split manifest must contain train, val/valid, and test "
                f"rows; found {', '.join(sorted(available_splits))}"
            )
        if np.all(groups != ""):
            group_splits = {
                split: set(groups[split_values == split])
                for split in ("train", "val", "test")
            }
            if (
                group_splits["train"] & group_splits["val"]
                or group_splits["train"] & group_splits["test"]
                or group_splits["val"] & group_splits["test"]
            ):
                raise ValueError("A patient/group ID appears in multiple data splits")
        train_indices = np.flatnonzero(split_values == "train")
        valid_indices = np.flatnonzero(split_values == "val")
        test_indices = np.flatnonzero(split_values == "test")
        train_counts = np.bincount(
            labels[train_indices], minlength=len(class_names)
        )
        missing_train_classes = [
            class_names[index]
            for index, count in enumerate(train_counts)
            if count == 0
        ]
        if missing_train_classes:
            raise ValueError(
                "Training split has no images for class(es): "
                + ", ".join(missing_train_classes)
            )
        args.split_strategy = "Provided train/val/test (test held out)"
        split_iterator = [
            (train_indices, valid_indices, test_indices),
        ]
    else:
        class_counts = np.bincount(labels, minlength=len(class_names))
        missing_classes = [
            class_names[index]
            for index, count in enumerate(class_counts)
            if count == 0
        ]
        if missing_classes:
            raise ValueError(
                "Training manifest has no images for class(es): "
                + ", ".join(missing_classes)
            )
        use_groups = bool(np.all(groups != ""))
        if use_groups:
            if len(np.unique(groups)) < args.folds:
                raise ValueError(
                    f"GroupKFold with {args.folds} folds needs at least "
                    f"{args.folds} unique patient/group IDs"
                )
            splitter = GroupKFold(n_splits=args.folds)
            splits = splitter.split(np.zeros(len(rows)), labels, groups)
            args.split_strategy = "GroupKFold(patient_id/group_id)"
        else:
            if int(class_counts.min()) < args.folds:
                raise ValueError(
                    f"StratifiedKFold with {args.folds} folds needs at least "
                    f"{args.folds} images per class; counts are "
                    + ", ".join(
                        f"{class_names[index]}={count}"
                        for index, count in enumerate(class_counts)
                    )
                )
            splitter = StratifiedKFold(
                n_splits=args.folds, shuffle=True, random_state=args.seed
            )
            splits = splitter.split(np.zeros(len(rows)), labels)
            args.split_strategy = "StratifiedKFold(no group identifiers available)"
        split_iterator = [
            (train_indices, valid_indices, np.asarray([], dtype=int))
            for train_indices, valid_indices in splits
        ]

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    results = []
    for fold, (train_indices, valid_indices, test_indices) in enumerate(
        split_iterator, start=1
    ):
        result = train_fold(
            rows, class_names, train_indices, valid_indices, args, device, fold
        )
        if len(test_indices):
            test_rows = [rows[index] for index in test_indices]
            test_transform = transforms.Compose(
                [
                    transforms.Resize((384, 384)),
                    transforms.ToTensor(),
                    transforms.Normalize(
                        (0.485, 0.456, 0.406),
                        (0.229, 0.224, 0.225),
                    ),
                ]
            )
            test_loader = DataLoader(
                BurnManifestDataset(test_rows, test_transform),
                batch_size=args.batch_size,
                shuffle=False,
                num_workers=args.num_workers,
                pin_memory=device.type == "cuda",
            )
            model = _make_model(num_classes=len(class_names)).to(device)
            checkpoint = torch.load(
                result["checkpoint"],
                map_location=device,
                weights_only=True,
            )
            model.load_state_dict(checkpoint["model_state_dict"], strict=True)
            test_targets, test_probabilities = _predict(
                model, test_loader, device, args.amp
            )
            result["test_metrics"] = calculate_metrics(
                test_targets, test_probabilities, class_names
            )
        results.append(result)

    summary = {
        "task": args.task,
        "model": "EfficientNetV2-Small",
        "class_mapping": {
            str(index): class_name for index, class_name in enumerate(class_names)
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
    if has_fixed_splits:
        summary["test_metrics"] = results[0]["test_metrics"]
    if args.task == "aihub_5stage":
        summary["stage_semantics"] = {
            "0": "1st-degree",
            "1": "2nd-degree superficial",
            "2": "2nd-degree deep",
            "3": "3rd-degree",
            "4": "4th-degree",
        }
    else:
        summary["caveat"] = (
            "External three-class experiment; second degree is combined and is "
            "not equivalent to the AI-Hub five-stage standard."
        )
    metrics_filename = (
        "evaluation_metrics.json" if has_fixed_splits else "cross_validation_metrics.json"
    )
    (args.output_dir / metrics_filename).write_text(
        json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(json.dumps(summary["metric_means"], ensure_ascii=False, indent=2))
    if has_fixed_splits:
        print("Held-out test metrics:")
        print(json.dumps(summary["test_metrics"], ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
