"""Evaluate BirdNET 3.0 audio pipeline on in-collection and other-species clips."""

from __future__ import annotations

import argparse
import json
import logging
import sys
from pathlib import Path
from typing import Any

import pandas as pd
from sklearn.metrics import classification_report

ML_SRC = Path(__file__).resolve().parents[1] / "src"
if str(ML_SRC) not in sys.path:
    sys.path.insert(0, str(ML_SRC))

from birdsight_ml.audio import AudioPredictor  # noqa: E402
from birdsight_ml.config import ML_ROOT, load_config  # noqa: E402
from birdsight_ml.schemas import load_species  # noqa: E402

logger = logging.getLogger(__name__)
SUPPORTED_EXTS = {".wav", ".mp3", ".ogg", ".flac"}


def main() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
    )
    parser = argparse.ArgumentParser(description="Evaluate BirdNET 3.0 on labeled audio clips.")
    parser.add_argument(
        "--dir",
        type=Path,
        default=ML_ROOT / "data" / "audio_test",
        help="Root directory with <species_code_or_label>/*.wav|mp3|ogg|flac layout.",
    )
    parser.add_argument("--config", type=Path, default=None, help="Optional path to config.yaml.")
    args = parser.parse_args()

    if not args.dir.is_dir():
        raise FileNotFoundError(f"Audio test directory not found: {args.dir}")

    cfg = load_config(args.config)
    registry = load_species(cfg.species_path)
    predictor = AudioPredictor(config=cfg, registry=registry)

    samples: list[tuple[Path, str, bool]] = []
    for subdir in sorted(args.dir.iterdir()):
        if not subdir.is_dir():
            continue
        sp = registry.get_by_code(subdir.name)
        is_in_collection = sp is not None
        label = sp.species_code if sp is not None else subdir.name
        for file_path in sorted(subdir.rglob("*")):
            if file_path.is_file() and file_path.suffix.lower() in SUPPORTED_EXTS:
                samples.append((file_path, label, is_in_collection))

    if not samples:
        raise ValueError(f"No audio files found under {args.dir}")

    rows: list[dict[str, Any]] = []
    in_col_rows: list[dict[str, Any]] = []
    other_rows: list[dict[str, Any]] = []

    for audio_path, true_label, is_in_collection in samples:
        result = predictor.predict(audio_path)
        top1 = result.top1
        pred_code = top1.species_code if top1 is not None else None
        top3_codes = [p.species_code or p.scientific_name for p in result.top3]

        row = {
            "group": "in_collection" if is_in_collection else "other_species",
            "file_path": str(audio_path),
            "true_label": true_label,
            "pred_species_code": pred_code or "",
            "pred_common_name": top1.common_name if top1 is not None else "",
            "pred_scientific_name": top1.scientific_name if top1 is not None else "",
            "in_collection": top1.in_collection if top1 is not None else False,
            "confidence": result.confidence,
            "status": result.status,
            "top3": "|".join(top3_codes),
            "n_windows_detected": (result.details or {}).get("n_windows_detected", 0),
            "latency_ms": result.latency_ms,
        }
        rows.append(row)
        if is_in_collection:
            in_col_rows.append(row)
        else:
            other_rows.append(row)

    # (a) Metrics for clips of the 25 target species
    in_collection_summary: dict[str, Any] = {"num_clips": len(in_col_rows)}
    if in_col_rows:
        n_in = len(in_col_rows)
        top1_hits = sum(1 for r in in_col_rows if r["pred_species_code"] == r["true_label"])
        top3_hits = sum(
            1 for r in in_col_rows if r["true_label"] in str(r["top3"]).split("|")
        )
        no_det_in = sum(1 for r in in_col_rows if r["status"] == "no_detection")
        y_true = [r["true_label"] for r in in_col_rows]
        y_pred = [r["pred_species_code"] or "__other_or_none__" for r in in_col_rows]
        present_labels = sorted(set(y_true))
        per_species = classification_report(
            y_true,
            y_pred,
            labels=present_labels,
            output_dict=True,
            zero_division=0,
        )

        sweep: list[dict[str, float | int]] = []
        for i in range(1, 10):
            threshold = round(0.1 * i, 1)
            accepted = [
                r
                for r in in_col_rows
                if r["pred_species_code"] and float(r["confidence"]) >= threshold
            ]
            acc_count = len(accepted)
            cov = round(acc_count / n_in, 4)
            acc = (
                round(
                    sum(1 for r in accepted if r["pred_species_code"] == r["true_label"])
                    / acc_count,
                    4,
                )
                if acc_count > 0
                else 0.0
            )
            sweep.append(
                {
                    "threshold": threshold,
                    "coverage": cov,
                    "accepted_count": acc_count,
                    "accepted_accuracy": acc,
                }
            )

        in_collection_summary.update(
            {
                "top1_accuracy": round(top1_hits / n_in, 4),
                "top3_accuracy": round(top3_hits / n_in, 4),
                "no_detection_count": no_det_in,
                "per_species": per_species,
                "threshold_sweep": sweep,
            }
        )

    # (b) Detections for clips of other species (none scored as correct)
    other_detections = [
        {
            "true_folder": r["true_label"],
            "file_path": r["file_path"],
            "pred_common_name": r["pred_common_name"],
            "pred_scientific_name": r["pred_scientific_name"],
            "in_collection": r["in_collection"],
            "confidence": r["confidence"],
            "status": r["status"],
        }
        for r in other_rows
    ]
    other_summary = {
        "num_clips": len(other_rows),
        "no_detection_count": sum(1 for r in other_rows if r["status"] == "no_detection"),
        "detections": other_detections,
    }

    reports_dir = cfg.reports_dir
    reports_dir.mkdir(parents=True, exist_ok=True)
    preds_csv = reports_dir / "audio_predictions.csv"
    metrics_json = reports_dir / "audio_metrics.json"

    pd.DataFrame(rows).to_csv(preds_csv, index=False)
    payload = {
        "model_name": cfg.audio.model_name,
        "open_set": cfg.audio.open_set,
        "in_collection_25": in_collection_summary,
        "other_species": other_summary,
    }
    with metrics_json.open("w", encoding="utf-8") as handle:
        json.dump(payload, handle, indent=2)

    if in_col_rows:
        print(
            f"(a) In-collection (n={in_collection_summary['num_clips']}): "
            f"Top-1={in_collection_summary['top1_accuracy']:.4f}, "
            f"Top-3={in_collection_summary['top3_accuracy']:.4f}, "
            f"no_detection={in_collection_summary['no_detection_count']}"
        )
    if other_rows:
        print(f"(b) Other species (n={other_summary['num_clips']}, not scored):")
        for d in other_detections:
            print(
                f"  [{d['true_folder']}] -> {d['pred_common_name'] or 'none'} "
                f"({d['pred_scientific_name']}) conf={d['confidence']:.4f} "
                f"in_collection={d['in_collection']} status={d['status']}"
            )
    print(f"Saved {metrics_json} and {preds_csv}")


if __name__ == "__main__":
    main()
