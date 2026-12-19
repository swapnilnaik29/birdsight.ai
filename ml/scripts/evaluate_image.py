"""Evaluate zero-shot and trained head, calibrate threshold, and print results table."""

from __future__ import annotations

import argparse
import logging
import sys
from pathlib import Path

ML_SRC = Path(__file__).resolve().parents[1] / "src"
if str(ML_SRC) not in sys.path:
    sys.path.insert(0, str(ML_SRC))

from birdsight_ml.config import load_config  # noqa: E402
from birdsight_ml.evaluate import evaluate_all  # noqa: E402


def main() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
    )
    parser = argparse.ArgumentParser(description="Evaluate image models and generate reports.")
    parser.add_argument("--config", type=Path, default=None, help="Optional path to config.yaml.")
    args = parser.parse_args()

    cfg = load_config(args.config)
    metrics = evaluate_all(config=cfg)

    print("\n=== BirdSight Image Evaluation ===")
    print(f"{'Split':<15} {'Model':<15} {'Samples':>8} {'Top-1':>8} {'Top-3':>8} {'Macro-F1':>9}")
    print("-" * 67)
    for split, models in metrics["splits"].items():
        for model_name in ("zero_shot", "trained_head"):
            row = models[model_name]
            print(
                f"{split:<15} {model_name:<15} {row['samples']:>8} "
                f"{row['top1']:>8.4f} {row['top3']:>8.4f} {row['macro_f1']:>9.4f}"
            )

    if metrics.get("open_set") is not None:
        oset = metrics["open_set"]
        status_note = (
            "updated config.yaml"
            if oset["threshold_updated_in_config"]
            else "kept existing config.yaml"
        )
        print(
            f"\n=== Open-Set Threshold Selection (known_cov >= {oset['min_known_coverage']:.0%}) ==="
        )
        print(
            f"Chosen threshold: {oset['chosen_min_confidence']:.2f} ({status_note}) | "
            f"unknown val={oset['unknown_validation_samples']}, "
            f"unknown test={oset['unknown_test_samples']}"
        )
        print(
            f"{'Split':<12} {'Known Cov':>10} {'Known Acc':>10} {'Unknown Rej':>12}"
        )
        print("-" * 48)
        for sp in ("validation", "test"):
            row = oset[sp]
            print(
                f"{sp:<12} {row['known_coverage']:>10.4f} "
                f"{row['known_accepted_acc']:>10.4f} {row['unknown_rejection_rate']:>12.4f}"
            )
    else:
        thresh = metrics["threshold_selection"]
        status_note = (
            "updated config.yaml"
            if thresh["threshold_updated_in_config"]
            else "kept existing config.yaml"
        )
        print(
            f"\nChosen threshold (val acc >= {thresh['target_accepted_accuracy']:.0%}, "
            f"cov >= {thresh['target_min_coverage']:.0%}): "
            f"{thresh['chosen_min_confidence']:.2f} ({status_note})"
        )
        print(
            f"  Validation -> coverage={thresh['validation']['coverage']:.4f}, "
            f"accepted_acc={thresh['validation']['accepted_accuracy']:.4f}"
        )
        print(
            f"  Test       -> coverage={thresh['test']['coverage']:.4f}, "
            f"accepted_acc={thresh['test']['accepted_accuracy']:.4f}"
        )
        if thresh.get("external_test") is not None:
            ext_t = thresh["external_test"]
            print(
                f"  External   -> coverage={ext_t['coverage']:.4f}, "
                f"accepted_acc={ext_t['accepted_accuracy']:.4f}"
            )

    if metrics.get("external_test") is not None:
        ext_info = metrics["external_test"]
        print(f"\nExternal test samples: n={ext_info['n']}")
        print("Per-class counts:", ext_info["per_class_counts"])

    print(f"\nReports written to: {cfg.reports_dir}")


if __name__ == "__main__":
    main()
