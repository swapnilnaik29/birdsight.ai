"""Extract BioCLIP 2 embeddings (train/validation/test) and train the image head."""

from __future__ import annotations

import argparse
import json
import logging
import sys
from pathlib import Path

ML_SRC = Path(__file__).resolve().parents[1] / "src"
if str(ML_SRC) not in sys.path:
    sys.path.insert(0, str(ML_SRC))

from birdsight_ml.config import load_config  # noqa: E402
from birdsight_ml.image import BioCLIP2Embedder, extract_embeddings, train_head  # noqa: E402


def main() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
    )
    parser = argparse.ArgumentParser(description="Extract BioCLIP 2 embeddings and train head.")
    parser.add_argument("--config", type=Path, default=None, help="Optional path to config.yaml.")
    args = parser.parse_args()

    cfg = load_config(args.config)
    embedder = BioCLIP2Embedder(model_id=cfg.image.model_id, batch_size=cfg.batch_size)

    for split in ("train", "validation", "test"):
        extract_embeddings(split, config=cfg, embedder=embedder)

    summary = train_head(config=cfg, embedder=embedder)
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
