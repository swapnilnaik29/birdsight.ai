"""CLI demo: identify a bird from an image or audio clip and print IdentifyResult JSON."""

from __future__ import annotations

import argparse
import logging
import sys
from pathlib import Path

ML_SRC = Path(__file__).resolve().parents[1] / "src"
if str(ML_SRC) not in sys.path:
    sys.path.insert(0, str(ML_SRC))

from birdsight_ml.config import load_config  # noqa: E402
from birdsight_ml.service import identify_audio, identify_image  # noqa: E402


def main() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
    )
    parser = argparse.ArgumentParser(description="Identify bird species from image or audio.")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--image", type=Path, help="Path to input image.")
    group.add_argument("--audio", type=Path, help="Path to input audio clip.")
    parser.add_argument("--config", type=Path, default=None, help="Optional path to config.yaml.")
    args = parser.parse_args()

    cfg = load_config(args.config) if args.config is not None else None
    result = (
        identify_image(args.image, config=cfg)
        if args.image is not None
        else identify_audio(args.audio, config=cfg)
    )
    print(result.model_dump_json(indent=2))


if __name__ == "__main__":
    main()
