import csv
from pathlib import Path

import pytest

from emergency_cdss.scripts.prepare_external_burn_manifest import (
    _index_split_images,
    prepare_manifest,
)


HEADERS = (
    "filename",
    "first degree",
    "second degree",
    "third degree",
    "unlabeled",
)


def write_table(path, rows, delimiter=","):
    with path.open("w", encoding="utf-8", newline="") as file:
        writer = csv.writer(file, delimiter=delimiter)
        writer.writerow(HEADERS)
        writer.writerows(rows)


def test_builds_manifest_and_excludes_unlabeled(tmp_path):
    images = tmp_path / "images"
    images.mkdir()
    (images / "first.jpg").write_bytes(b"image")
    (images / "second.jpg").write_bytes(b"image")
    (images / "third.jpg").write_bytes(b"image")
    source = tmp_path / "labels.tsv"
    write_table(
        source,
        [
            ("first.jpg", "1", "0", "0", "0"),
            ("second.jpg", "0", "1", "0", "0"),
            ("third.jpg", "0", "0", "1", "0"),
            ("#NAME?", "0", "0", "0", "1"),
        ],
        delimiter="\t",
    )
    output = tmp_path / "generated" / "manifest.csv"

    counts = prepare_manifest(source, images, output)

    with output.open(encoding="utf-8-sig", newline="") as file:
        result = list(csv.DictReader(file))
    assert [row["class_name"] for row in result] == [
        "first_degree",
        "second_degree",
        "third_degree",
    ]
    assert all((images / Path(row["path"]).name).is_file() for row in result)
    assert counts == {
        "first_degree": 1,
        "second_degree": 1,
        "third_degree": 1,
        "unlabeled_skipped": 1,
        "included": 3,
    }


def test_rejects_non_one_hot_labeled_rows(tmp_path):
    images = tmp_path / "images"
    images.mkdir()
    (images / "bad.jpg").write_bytes(b"image")
    source = tmp_path / "labels.csv"
    write_table(source, [("bad.jpg", "1", "1", "0", "0")])

    with pytest.raises(ValueError, match="exactly one burn class"):
        prepare_manifest(source, images, tmp_path / "manifest.csv")


def test_rejects_second_degree_rows_with_no_real_filename(tmp_path):
    images = tmp_path / "images"
    images.mkdir()
    source = tmp_path / "labels.csv"
    write_table(source, [("#NAME?", "0", "1", "0", "0")])

    with pytest.raises(ValueError, match="Invalid filename"):
        prepare_manifest(source, images, tmp_path / "manifest.csv")


def test_rejects_missing_image_file(tmp_path):
    images = tmp_path / "images"
    images.mkdir()
    source = tmp_path / "labels.csv"
    write_table(source, [("missing.jpg", "1", "0", "0", "0")])

    with pytest.raises(FileNotFoundError, match="does not exist"):
        prepare_manifest(source, images, tmp_path / "manifest.csv")


def test_rejects_image_paths_outside_image_root(tmp_path):
    images = tmp_path / "images"
    images.mkdir()
    source = tmp_path / "labels.csv"
    write_table(source, [("../outside.jpg", "1", "0", "0", "0")])

    with pytest.raises(ValueError, match="escapes the image root"):
        prepare_manifest(source, images, tmp_path / "manifest.csv")


def test_preserves_train_val_test_splits_in_generated_manifest(tmp_path):
    data_root = tmp_path / "burn-data"
    for split in ("train", "valid", "test"):
        (data_root / split).mkdir(parents=True)
    rows = []
    for split in ("train", "valid", "test"):
        class_labels = (
            ("1", "0", "0", "0"),
            ("0", "1", "0", "0"),
            ("0", "0", "1", "0"),
        )
        for index, label in enumerate(class_labels):
            filename = f"{split}-{index}.jpg"
            (data_root / split / filename).write_bytes(b"image")
            rows.append((filename, *label))
    rows.append(("not-present.jpg", "0", "0", "0", "1"))
    source = tmp_path / "classes.csv"
    write_table(source, rows)
    output = tmp_path / "manifest.csv"

    counts = prepare_manifest(source, None, output, data_root=data_root)

    with output.open(encoding="utf-8-sig", newline="") as file:
        manifest = list(csv.DictReader(file))
    assert len(manifest) == 9
    assert {row["split"] for row in manifest} == {"train", "val", "test"}
    assert counts["unlabeled_skipped"] == 1
    assert counts["train_first_degree"] == 1
    assert counts["val_second_degree"] == 1
    assert counts["test_third_degree"] == 1


def test_rejects_ambiguous_filename_across_splits(tmp_path):
    data_root = tmp_path / "burn-data"
    for split in ("train", "val", "test"):
        (data_root / split).mkdir(parents=True)
    for split in ("train", "test"):
        (data_root / split / "duplicate.jpg").write_bytes(b"image")

    with pytest.raises(ValueError, match="ambiguous"):
        _index_split_images(data_root)
