"""Export 40 random unknown Birds-525 species for open-set threshold calibration."""

from __future__ import annotations

import argparse
import logging
import random
import re
import sys
from pathlib import Path

from datasets import load_dataset

ML_SRC = Path(__file__).resolve().parents[1] / "src"
if str(ML_SRC) not in sys.path:
    sys.path.insert(0, str(ML_SRC))

from birdsight_ml.config import ML_ROOT, load_config  # noqa: E402

REPO = "yashikota/birds-525-species-image-classification"
MIN_SIDE = 96
NUM_UNKNOWN_CLASSES = 40
IMAGES_PER_CLASS = 5

logger = logging.getLogger(__name__)


def _slug(label: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", label.lower()).strip("_")


def main() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
    )
    parser = argparse.ArgumentParser(description="Export 40 random unknown species splits.")
    parser.add_argument("--config", type=Path, default=None, help="Optional path to config.yaml.")
    parser.add_argument(
        "--chosen",
        type=Path,
        default=ML_ROOT / "configs" / "chosen.txt",
        help="Path to chosen.txt containing the 25 known Birds-525 labels.",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=ML_ROOT / "data" / "unknown",
        help="Output root for unknown validation/test folders.",
    )
    args = parser.parse_args()

    cfg = load_config(args.config)
    if not args.chosen.is_file():
        raise FileNotFoundError(f"Chosen labels file not found: {args.chosen}")

    chosen = {
        line.strip()
        for line in args.chosen.read_text(encoding="utf-8-sig").splitlines()
        if line.strip()
    }

    ds = load_dataset(REPO)
    all_names: list[str] = list(ds["train"].features["label"].names)
    candidates = sorted(name for name in all_names if name not in chosen)
    if len(candidates) < NUM_UNKNOWN_CLASSES:
        raise ValueError(
            f"Only {len(candidates)} candidate unknown classes available; need {NUM_UNKNOWN_CLASSES}."
        )

    rng = random.Random(cfg.seed)
    selected_names = sorted(rng.sample(candidates, NUM_UNKNOWN_CLASSES))
    selected_ids = {all_names.index(name): name for name in selected_names}

    for split in ("validation", "test"):
        labels = ds[split]["label"]
        per_class_saved: dict[int, int] = {cls_id: 0 for cls_id in selected_ids}
        split_dir = args.out_dir / split
        split_dir.mkdir(parents=True, exist_ok=True)

        for idx, cls_id in enumerate(labels):
            if cls_id not in selected_ids:
                continue
            if per_class_saved[cls_id] >= IMAGES_PER_CLASS:
                continue

            img = ds[split][idx]["image"].convert("RGB")
            if min(img.size) < MIN_SIDE:
                continue

            class_slug = _slug(selected_ids[cls_id])
            out_class_dir = split_dir / class_slug
            out_class_dir.mkdir(parents=True, exist_ok=True)
            saved_idx = per_class_saved[cls_id]
            img.save(out_class_dir / f"{split}_{saved_idx:03d}.jpg", quality=95)
            per_class_saved[cls_id] += 1

        total = sum(per_class_saved.values())
        print(f"{split}: exported {total} images across {len(selected_ids)} unknown classes to {split_dir}")


if __name__ == "__main__":
    main()
