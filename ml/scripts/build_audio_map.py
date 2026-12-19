"""Build ml/configs/audio_species_map.yaml by matching species.yaml to BirdNET 3.0 labels."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import yaml

ML_SRC = Path(__file__).resolve().parents[1] / "src"
if str(ML_SRC) not in sys.path:
    sys.path.insert(0, str(ML_SRC))

from birdsight_ml.config import load_config  # noqa: E402
from birdsight_ml.schemas import load_species  # noqa: E402

# Known taxonomic synonyms (bidirectional) for exact scientific-name matching.
SCIENTIFIC_SYNONYMS: dict[str, list[str]] = {
    "spatula clypeata": ["anas clypeata"],
    "anas clypeata": ["spatula clypeata"],
    "grus virgo": ["anthropoides virgo"],
    "anthropoides virgo": ["grus virgo"],
    "calidris pygmaea": ["eurynorhynchus pygmeus"],
    "eurynorhynchus pygmeus": ["calidris pygmaea"],
    "ardeotis nigriceps": ["choriotis nigriceps"],
    "choriotis nigriceps": ["ardeotis nigriceps"],
}


def _normalize_sci(name: str) -> str:
    return " ".join(name.replace("_", " ").replace("-", " ").strip().lower().split())


def _build_label_index(species_list: list[str]) -> dict[str, str]:
    index: dict[str, str] = {}
    for label in species_list:
        sci_part = label.split("_", 1)[0]
        key = _normalize_sci(sci_part)
        index.setdefault(key, label)
    return index


def main() -> None:
    parser = argparse.ArgumentParser(description="Map species.yaml to BirdNET 3.0 labels.")
    parser.add_argument("--config", type=Path, default=None, help="Optional path to config.yaml.")
    args = parser.parse_args()

    cfg = load_config(args.config)
    registry = load_species(cfg.species_path)

    import birdnet

    model = birdnet.load("acoustic", "3.0", "onnx")
    label_index = _build_label_index(list(model.species_list))

    mapping: dict[str, str | None] = {}
    matched: list[tuple[str, str]] = []
    unmatched: list[tuple[str, str]] = []

    for sp in registry.entries:
        sci_key = _normalize_sci(sp.scientific_name)
        candidates = [sci_key, *SCIENTIFIC_SYNONYMS.get(sci_key, [])]
        found_label: str | None = None
        for cand in candidates:
            if cand in label_index:
                found_label = label_index[cand]
                break
        mapping[sp.species_code] = found_label
        if found_label is not None:
            matched.append((sp.species_code, found_label))
        else:
            unmatched.append((sp.species_code, sp.scientific_name))

    out_path = cfg.audio_map_path
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with out_path.open("w", encoding="utf-8") as handle:
        yaml.safe_dump(mapping, handle, sort_keys=False, allow_unicode=True)

    print(f"Wrote {out_path} ({len(matched)} matched, {len(unmatched)} unmatched)")
    print("\nMatched:")
    for code, label in matched:
        print(f"  {code}: {label}")
    print("\nUnmatched:")
    if unmatched:
        for code, sci in unmatched:
            print(f"  {code}: {sci}")
    else:
        print("  (none)")


if __name__ == "__main__":
    main()
