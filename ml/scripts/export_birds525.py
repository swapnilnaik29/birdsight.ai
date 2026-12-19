"""List Birds-525 labels, or export chosen classes to ml/data/processed/birds525/<split>/<slug>/."""
import argparse, pathlib, re
from datasets import load_dataset

REPO = "yashikota/birds-525-species-image-classification"
ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "data" / "processed" / "birds525"
MIN_SIDE = 96  # skip tiny images
slug = lambda s: re.sub(r"[^a-z0-9]+", "_", s.lower()).strip("_")

ap = argparse.ArgumentParser()
ap.add_argument("--list", action="store_true", help="write all labels to configs/birds525_labels.txt")
ap.add_argument("--export", help="text file, one exact label per line (e.g. FLAMINGO)")
a = ap.parse_args()

ds = load_dataset(REPO)  # first run downloads ~2 GB and caches it
names = ds["train"].features["label"].names

if a.list:
    path = ROOT / "configs" / "birds525_labels.txt"
    path.write_text("\n".join(names))
    print(f"{len(names)} labels written to {path}")

if a.export:
    wanted = [l.strip() for l in open(a.export) if l.strip()]
    missing = [w for w in wanted if w not in names]
    if missing:
        raise SystemExit(f"Not found: {missing}")
    ids = {names.index(w) for w in wanted}
    for split in ds:
        labels = ds[split]["label"]                      # reads labels only, no image decoding
        idx = [i for i, l in enumerate(labels) if l in ids]
        for n, i in enumerate(idx):
            ex = ds[split][i]
            img = ex["image"].convert("RGB")
            if min(img.size) < MIN_SIDE:
                continue
            d = OUT / split / slug(names[ex["label"]])
            d.mkdir(parents=True, exist_ok=True)
            img.save(d / f"{split}_{n:05d}.jpg", quality=95)
        print(f"{split}: exported {len(idx)} candidate images")