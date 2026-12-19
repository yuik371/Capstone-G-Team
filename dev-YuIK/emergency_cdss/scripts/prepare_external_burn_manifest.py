"""Build a three-class external-burn manifest from a labeled CSV/TSV table.

The table must contain ``filename``, ``first degree``, ``second degree``,
``third degree``, and ``unlabeled`` columns with one-hot 0/1 values.
Unlabeled rows are excluded. This mapping is an external three-class
experiment and is not equivalent to the AI-Hub five-stage burn standard.
"""

from __future__ import annotations

import argparse
import csv
from pathlib import Path


CLASS_COLUMNS = {
    "first degree": "first_degree",
    "second degree": "second_degree",
    "third degree": "third_degree",
}
REQUIRED_COLUMNS = {"filename", "unlabeled", *CLASS_COLUMNS}
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".webp", ".tif", ".tiff"}


def _read_rows(path: Path) -> tuple[list[dict[str, str]], list[str]]:
    with path.open("r", encoding="utf-8-sig", newline="") as file:
        sample = file.read(8192)
        file.seek(0)
        try:
            dialect = csv.Sniffer().sniff(sample, delimiters=",\t;")
        except csv.Error:
            dialect = csv.excel
        reader = csv.DictReader(file, dialect=dialect)
        if not reader.fieldnames:
            raise ValueError(f"No header row found in {path}")
        normalized = [name.strip().casefold() for name in reader.fieldnames]
        missing = REQUIRED_COLUMNS - set(normalized)
        if missing:
            raise ValueError(
                f"Annotation table is missing columns: {', '.join(sorted(missing))}"
            )
        reader.fieldnames = normalized
        return list(reader), normalized


def _binary_flag(value: str | None, column: str, line: int) -> int:
    if value is None:
        raise ValueError(f"Missing {column!r} flag at line {line}")
    normalized = value.strip()
    if normalized in {"0", "0.0"}:
        return 0
    if normalized in {"1", "1.0"}:
        return 1
    raise ValueError(
        f"Expected 0 or 1 for {column!r} at line {line}, got {value!r}"
    )


def prepare_manifest(
    annotations_path: Path,
    images_dir: Path,
    output_path: Path,
) -> dict[str, int]:
    rows, _ = _read_rows(annotations_path)
    images_root = images_dir.resolve(strict=True)
    if not images_root.is_dir():
        raise NotADirectoryError(f"Image root is not a directory: {images_root}")

    manifest: list[dict[str, str]] = []
    counts = {class_name: 0 for class_name in CLASS_COLUMNS.values()}
    counts["unlabeled_skipped"] = 0
    for line, row in enumerate(rows, start=2):
        unlabeled = _binary_flag(row.get("unlabeled"), "unlabeled", line)
        labels = {
            class_name: _binary_flag(row.get(column), column, line)
            for column, class_name in CLASS_COLUMNS.items()
        }
        filename = (row.get("filename") or "").strip()
        if unlabeled:
            if any(labels.values()):
                raise ValueError(
                    f"Unlabeled row also has a burn class selected at line {line}"
                )
            counts["unlabeled_skipped"] += 1
            continue
        if sum(labels.values()) != 1:
            raise ValueError(
                f"Expected exactly one burn class at line {line}, got {labels}"
            )
        if not filename or filename.casefold() in {"#name?", "nan", "none"}:
            raise ValueError(f"Invalid filename at annotation line {line}: {filename!r}")

        image_path = (images_root / filename).resolve()
        try:
            image_path.relative_to(images_root)
        except ValueError as exc:
            raise ValueError(
                f"Image path escapes the image root at line {line}: {filename!r}"
            ) from exc
        if image_path.suffix.casefold() not in IMAGE_EXTENSIONS:
            raise ValueError(f"Unsupported image extension at line {line}: {filename!r}")
        if not image_path.is_file():
            raise FileNotFoundError(
                f"Image listed at annotation line {line} does not exist: {image_path}"
            )

        class_name = next(name for name, selected in labels.items() if selected)
        manifest.append({"path": str(image_path), "class_name": class_name})
        counts[class_name] += 1

    if not manifest:
        raise ValueError("No labeled burn images found in the annotation table")
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with output_path.open("w", encoding="utf-8-sig", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=("path", "class_name"))
        writer.writeheader()
        writer.writerows(manifest)
    counts["included"] = len(manifest)
    return counts


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--annotations", type=Path, required=True)
    parser.add_argument("--images-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    counts = prepare_manifest(args.annotations, args.images_dir, args.output)
    print(f"Manifest written to: {args.output.resolve()}")
    for label, count in counts.items():
        print(f"{label}: {count}")


if __name__ == "__main__":
    main()
