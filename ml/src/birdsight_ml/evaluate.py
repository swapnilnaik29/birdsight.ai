"""Evaluation suite for zero-shot BioCLIP 2 and trained LogisticRegression image head."""

from __future__ import annotations

import json
import logging
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd

from birdsight_ml.config import MLConfig, load_config, update_image_min_confidence
from birdsight_ml.image import (
    BioCLIP2Embedder,
    extract_embeddings,
    zero_shot_predict_embeddings,
)
from birdsight_ml.schemas import SpeciesRegistry, load_species

logger = logging.getLogger(__name__)

SWEEP_THRESHOLDS = [round(0.05 * i, 2) for i in range(1, 20)]  # 0.05 .. 0.95
TARGET_ACCEPTED_ACCURACY = 0.95
TARGET_MIN_COVERAGE = 0.80
OPEN_SET_MIN_KNOWN_COVERAGE = 0.90


def _topk_accuracy(y_true: np.ndarray, probs: np.ndarray, k: int) -> float:
    effective_k = min(k, probs.shape[1])
    topk = np.argsort(probs, axis=1)[:, -effective_k:]
    hits = [int(y_true[i] in topk[i]) for i in range(len(y_true))]
    return float(np.mean(hits)) if hits else 0.0


def _compute_threshold_stats(
    y_true: np.ndarray,
    probs: np.ndarray,
    threshold: float,
) -> dict[str, float | int]:
    max_probs = np.max(probs, axis=1)
    y_pred = np.argmax(probs, axis=1)
    accepted = max_probs >= threshold
    accepted_count = int(np.sum(accepted))
    total_count = int(len(y_true))
    coverage = float(accepted_count / total_count) if total_count > 0 else 0.0
    accepted_acc = (
        float(np.mean(y_pred[accepted] == y_true[accepted])) if accepted_count > 0 else 0.0
    )
    return {
        "threshold": float(threshold),
        "coverage": round(coverage, 4),
        "accepted_count": accepted_count,
        "total_count": total_count,
        "accepted_accuracy": round(accepted_acc, 4),
    }


def _most_confused_pairs(
    cm: np.ndarray,
    classes: list[str],
    top_n: int = 10,
) -> list[dict[str, Any]]:
    pairs: list[dict[str, Any]] = []
    for i, true_code in enumerate(classes):
        for j, pred_code in enumerate(classes):
            if i == j:
                continue
            count = int(cm[i, j])
            if count > 0:
                pairs.append(
                    {"true": true_code, "predicted": pred_code, "count": count}
                )
    pairs.sort(key=lambda item: (-int(item["count"]), str(item["true"]), str(item["predicted"])))
    return pairs[:top_n]


def _save_normalized_confusion_matrix(
    cm: np.ndarray,
    labels: list[str],
    output_path: Path,
) -> None:
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    row_sums = cm.sum(axis=1, keepdims=True)
    norm_cm = np.divide(
        cm.astype(np.float64),
        row_sums,
        out=np.zeros_like(cm, dtype=np.float64),
        where=row_sums > 0,
    )

    output_path.parent.mkdir(parents=True, exist_ok=True)
    fig_size = max(10.0, len(labels) * 0.5)
    fig, ax = plt.subplots(figsize=(fig_size, fig_size))
    im = ax.imshow(norm_cm, interpolation="nearest", cmap="Blues", vmin=0.0, vmax=1.0)
    fig.colorbar(im, ax=ax, fraction=0.046, pad=0.04)

    ax.set(
        xticks=np.arange(len(labels)),
        yticks=np.arange(len(labels)),
        xticklabels=labels,
        yticklabels=labels,
        xlabel="Predicted Species",
        ylabel="True Species",
        title="Test Set Confusion Matrix (Row-Normalized)",
    )
    plt.setp(ax.get_xticklabels(), rotation=45, ha="right", rotation_mode="anchor")

    for i in range(norm_cm.shape[0]):
        for j in range(norm_cm.shape[1]):
            val = norm_cm[i, j]
            if val >= 0.01 or i == j:
                ax.text(
                    j,
                    i,
                    f"{val:.2f}",
                    ha="center",
                    va="center",
                    color="white" if val > 0.5 else "black",
                    fontsize=6.5,
                )

    fig.tight_layout()
    fig.savefig(output_path, dpi=180)
    plt.close(fig)


def _evaluate_predictions(
    *,
    split: str,
    model_label: str,
    y_true: np.ndarray,
    probs: np.ndarray,
    classes: list[str],
    registry: SpeciesRegistry,
) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    from sklearn.metrics import classification_report, f1_score

    y_pred = np.argmax(probs, axis=1)
    top1 = _topk_accuracy(y_true, probs, k=1)
    top3 = _topk_accuracy(y_true, probs, k=3)
    macro_f1 = float(f1_score(y_true, y_pred, average="macro", zero_division=0))

    label_indices = list(range(len(classes)))
    report = classification_report(
        y_true,
        y_pred,
        labels=label_indices,
        target_names=classes,
        output_dict=True,
        zero_division=0,
    )

    per_class_rows: list[dict[str, Any]] = []
    for code in classes:
        stats = report.get(code, {})
        info = registry.get_by_code(code)
        per_class_rows.append(
            {
                "split": split,
                "model": model_label,
                "species_code": code,
                "common_name": info.common_name if info else code,
                "precision": round(float(stats.get("precision", 0.0)), 4),
                "recall": round(float(stats.get("recall", 0.0)), 4),
                "f1": round(float(stats.get("f1-score", 0.0)), 4),
                "support": int(stats.get("support", 0)),
            }
        )

    summary = {
        "samples": int(len(y_true)),
        "top1": round(top1, 4),
        "top3": round(top3, 4),
        "macro_f1": round(macro_f1, 4),
    }
    return summary, per_class_rows


def _compute_open_set_stats(
    y_true_known: np.ndarray,
    probs_known: np.ndarray,
    probs_unknown: np.ndarray,
    threshold: float,
) -> dict[str, float]:
    known_max = np.max(probs_known, axis=1)
    known_pred = np.argmax(probs_known, axis=1)
    accepted = known_max >= threshold
    known_coverage = float(np.mean(accepted)) if len(y_true_known) > 0 else 0.0
    known_acc = (
        float(np.mean(known_pred[accepted] == y_true_known[accepted]))
        if np.any(accepted)
        else 0.0
    )
    unknown_max = np.max(probs_unknown, axis=1)
    unknown_rej = float(np.mean(unknown_max < threshold)) if len(unknown_max) > 0 else 0.0
    return {
        "threshold": float(threshold),
        "known_coverage": round(known_coverage, 4),
        "known_accepted_acc": round(known_acc, 4),
        "unknown_rejection_rate": round(unknown_rej, 4),
    }


def _save_open_set_curve(
    sweep_df: pd.DataFrame,
    chosen_threshold: float,
    output_path: Path,
) -> None:
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    output_path.parent.mkdir(parents=True, exist_ok=True)
    fig, ax = plt.subplots(figsize=(8.0, 5.0))
    ax.plot(
        sweep_df["threshold"],
        sweep_df["known_coverage"],
        marker="o",
        label="Known Coverage",
    )
    ax.plot(
        sweep_df["threshold"],
        sweep_df["unknown_rejection_rate"],
        marker="s",
        label="Unknown Rejection Rate",
    )
    ax.axvline(
        chosen_threshold,
        color="red",
        linestyle="--",
        label=f"Chosen Threshold ({chosen_threshold:.2f})",
    )
    ax.axhline(
        OPEN_SET_MIN_KNOWN_COVERAGE,
        color="gray",
        linestyle=":",
        label=f"Min Known Coverage ({OPEN_SET_MIN_KNOWN_COVERAGE:.0%})",
    )
    ax.set(
        xlabel="Confidence Threshold",
        ylabel="Rate",
        title="Open-Set Validation: Known Coverage vs Unknown Rejection",
        xlim=(0.0, 1.0),
        ylim=(0.0, 1.05),
    )
    ax.grid(True, alpha=0.3)
    ax.legend(loc="best")
    fig.tight_layout()
    fig.savefig(output_path, dpi=160)
    plt.close(fig)


def _has_external_test(config: MLConfig) -> bool:
    ext_dir = config.external_test_dir
    if not ext_dir.is_dir():
        return False
    allowed = {ext.lower() for ext in config.image.allowed_extensions}
    return any(p.is_file() and p.suffix.lower() in allowed for p in ext_dir.rglob("*"))


def evaluate_all(
    config: MLConfig | None = None,
    embedder: BioCLIP2Embedder | None = None,
) -> dict[str, Any]:
    """Evaluate zero-shot and trained LogisticRegression head; update config threshold."""
    import joblib
    from sklearn.metrics import confusion_matrix

    cfg = config or load_config()
    registry = load_species(cfg.species_path)

    head_path = cfg.model_head_path
    if not head_path.is_file():
        raise FileNotFoundError(
            f"Trained image head not found at {head_path}. Run train_image.py first."
        )

    artifact = joblib.load(head_path)
    clf = artifact["model"]
    classes: list[str] = list(artifact["classes"])
    code_to_idx = {code: idx for idx, code in enumerate(classes)}

    active_embedder = embedder or BioCLIP2Embedder(
        model_id=cfg.image.model_id,
        batch_size=cfg.batch_size,
    )

    splits_to_eval = ["validation", "test"]
    if _has_external_test(cfg):
        splits_to_eval.append("external_test")

    results_by_split: dict[str, dict[str, Any]] = {}
    per_class_rows: list[dict[str, Any]] = []
    text_embeddings: np.ndarray | None = None

    val_y_true: np.ndarray | None = None
    val_head_probs: np.ndarray | None = None
    test_y_true: np.ndarray | None = None
    test_head_probs: np.ndarray | None = None
    ext_y_true: np.ndarray | None = None
    ext_head_probs: np.ndarray | None = None
    ext_class_counts: dict[str, int] | None = None

    for split in splits_to_eval:
        x_split, y_codes, _ = extract_embeddings(split, config=cfg, embedder=active_embedder)
        mask = np.array([c in code_to_idx for c in y_codes], dtype=bool)
        if not np.any(mask):
            logger.warning("Skipping split '%s': no samples matched trained classes.", split)
            continue

        x_eval = x_split[mask]
        filtered_codes = y_codes[mask]
        y_true = np.array([code_to_idx[c] for c in filtered_codes], dtype=np.int64)

        # 1. Trained LogisticRegression head
        head_probs = clf.predict_proba(x_eval)
        head_summary, head_rows = _evaluate_predictions(
            split=split,
            model_label="trained_head",
            y_true=y_true,
            probs=head_probs,
            classes=classes,
            registry=registry,
        )
        per_class_rows.extend(head_rows)

        # 2. Zero-shot baseline restricted to the trained/target classes
        zs_probs_full, zs_codes, text_embeddings = zero_shot_predict_embeddings(
            x_eval,
            config=cfg,
            embedder=active_embedder,
            text_embeddings=text_embeddings,
        )
        zs_idx = {code: idx for idx, code in enumerate(zs_codes)}
        zs_probs = zs_probs_full[:, [zs_idx[c] for c in classes]]
        zs_summary, zs_rows = _evaluate_predictions(
            split=split,
            model_label="zero_shot",
            y_true=y_true,
            probs=zs_probs,
            classes=classes,
            registry=registry,
        )
        per_class_rows.extend(zs_rows)

        results_by_split[split] = {
            "trained_head": head_summary,
            "zero_shot": zs_summary,
        }

        if split == "validation":
            val_y_true = y_true
            val_head_probs = head_probs
        elif split == "test":
            test_y_true = y_true
            test_head_probs = head_probs
        elif split == "external_test":
            ext_y_true = y_true
            ext_head_probs = head_probs
            unique, counts = np.unique(filtered_codes, return_counts=True)
            ext_class_counts = {str(u): int(c) for u, c in zip(unique, counts, strict=True)}

    if val_y_true is None or val_head_probs is None:
        raise RuntimeError("Validation split evaluation failed; cannot select threshold.")
    if test_y_true is None or test_head_probs is None:
        raise RuntimeError("Test split evaluation failed; cannot build confusion matrix.")

    # Closed-set threshold sweep on VALIDATION only
    sweep_rows = [
        _compute_threshold_stats(val_y_true, val_head_probs, t) for t in SWEEP_THRESHOLDS
    ]
    reports_dir = cfg.reports_dir
    reports_dir.mkdir(parents=True, exist_ok=True)

    has_open_set = (
        (cfg.unknown_dir / "validation").is_dir()
        and (cfg.unknown_dir / "test").is_dir()
    )

    open_set_payload: dict[str, Any] | None = None
    open_set_curve_path: Path | None = None
    open_set_sweep_path: Path | None = None

    if has_open_set:
        x_unk_val, _, _ = extract_embeddings(
            "unknown_validation", config=cfg, embedder=active_embedder
        )
        x_unk_test, _, _ = extract_embeddings(
            "unknown_test", config=cfg, embedder=active_embedder
        )
        unk_val_probs = clf.predict_proba(x_unk_val)
        unk_test_probs = clf.predict_proba(x_unk_test)

        open_sweep_rows = [
            _compute_open_set_stats(val_y_true, val_head_probs, unk_val_probs, t)
            for t in SWEEP_THRESHOLDS
        ]
        open_qualifying = [
            row
            for row in open_sweep_rows
            if float(row["known_coverage"]) >= OPEN_SET_MIN_KNOWN_COVERAGE
        ]
        if open_qualifying:
            chosen_open_row = max(
                open_qualifying,
                key=lambda row: (
                    float(row["unknown_rejection_rate"]),
                    float(row["known_accepted_acc"]),
                    float(row["known_coverage"]),
                ),
            )
            chosen_threshold = float(chosen_open_row["threshold"])
            update_image_min_confidence(chosen_threshold, config_path=cfg.config_path)
            threshold_updated = True
            logger.info(
                "Open-set selected image.min_confidence=%.2f on validation "
                "(known_cov=%.4f, known_acc=%.4f, unknown_rej=%.4f) -> saved to %s",
                chosen_threshold,
                chosen_open_row["known_coverage"],
                chosen_open_row["known_accepted_acc"],
                chosen_open_row["unknown_rejection_rate"],
                cfg.config_path,
            )
        else:
            chosen_threshold = float(cfg.image.min_confidence)
            chosen_open_row = _compute_open_set_stats(
                val_y_true, val_head_probs, unk_val_probs, chosen_threshold
            )
            threshold_updated = False
            logger.warning(
                "No open-set validation threshold satisfied known_coverage >= %.2f; "
                "keeping existing image.min_confidence=%.2f without modifying %s.",
                OPEN_SET_MIN_KNOWN_COVERAGE,
                chosen_threshold,
                cfg.config_path,
            )

        open_test_stats = _compute_open_set_stats(
            test_y_true, test_head_probs, unk_test_probs, chosen_threshold
        )
        open_set_sweep_df = pd.DataFrame(open_sweep_rows)
        open_set_sweep_path = reports_dir / "threshold_sweep_open_set.csv"
        open_set_sweep_df.to_csv(open_set_sweep_path, index=False)

        open_set_curve_path = reports_dir / "open_set_threshold_curve.png"
        _save_open_set_curve(open_set_sweep_df, chosen_threshold, open_set_curve_path)

        chosen_row = _compute_threshold_stats(val_y_true, val_head_probs, chosen_threshold)
        open_set_payload = {
            "min_known_coverage": OPEN_SET_MIN_KNOWN_COVERAGE,
            "threshold_updated_in_config": threshold_updated,
            "chosen_min_confidence": chosen_threshold,
            "unknown_validation_samples": int(len(x_unk_val)),
            "unknown_test_samples": int(len(x_unk_test)),
            "validation": chosen_open_row,
            "test": open_test_stats,
        }
    else:
        qualifying = [
            row
            for row in sweep_rows
            if float(row["accepted_accuracy"]) >= TARGET_ACCEPTED_ACCURACY
            and float(row["coverage"]) >= TARGET_MIN_COVERAGE
            and int(row["accepted_count"]) > 0
        ]
        if qualifying:
            chosen_row = min(qualifying, key=lambda row: float(row["threshold"]))
            chosen_threshold = float(chosen_row["threshold"])
            update_image_min_confidence(chosen_threshold, config_path=cfg.config_path)
            threshold_updated = True
            logger.info(
                "Selected image.min_confidence=%.2f on validation (acc=%.4f, cov=%.4f) -> saved to %s",
                chosen_threshold,
                chosen_row["accepted_accuracy"],
                chosen_row["coverage"],
                cfg.config_path,
            )
        else:
            chosen_threshold = float(cfg.image.min_confidence)
            chosen_row = _compute_threshold_stats(val_y_true, val_head_probs, chosen_threshold)
            threshold_updated = False
            logger.warning(
                "No validation threshold met accepted_accuracy >= %.2f AND coverage >= %.2f; "
                "keeping existing image.min_confidence=%.2f without modifying %s.",
                TARGET_ACCEPTED_ACCURACY,
                TARGET_MIN_COVERAGE,
                chosen_threshold,
                cfg.config_path,
            )

    test_threshold_stats = _compute_threshold_stats(test_y_true, test_head_probs, chosen_threshold)
    ext_threshold_stats = (
        _compute_threshold_stats(ext_y_true, ext_head_probs, chosen_threshold)
        if ext_y_true is not None and ext_head_probs is not None
        else None
    )

    # Test confusion matrix + top 10 most confused pairs
    test_pred = np.argmax(test_head_probs, axis=1)
    cm = confusion_matrix(test_y_true, test_pred, labels=list(range(len(classes))))

    cm_path = reports_dir / "confusion_matrix.png"
    _save_normalized_confusion_matrix(cm, classes, cm_path)

    per_class_path = reports_dir / "per_class.csv"
    pd.DataFrame(per_class_rows).to_csv(per_class_path, index=False)

    sweep_path = reports_dir / "threshold_sweep.csv"
    pd.DataFrame(sweep_rows).to_csv(sweep_path, index=False)

    most_confused = _most_confused_pairs(cm, classes, top_n=10)
    metrics_payload: dict[str, Any] = {
        "model_name": cfg.image.model_name,
        "embedder_id": artifact.get("embedder_id", cfg.image.model_id),
        "best_C": artifact.get("C"),
        "num_classes": len(classes),
        "splits": results_by_split,
        "threshold_selection": {
            "target_accepted_accuracy": TARGET_ACCEPTED_ACCURACY,
            "target_min_coverage": TARGET_MIN_COVERAGE,
            "threshold_updated_in_config": threshold_updated,
            "chosen_min_confidence": chosen_threshold,
            "validation": chosen_row,
            "test": test_threshold_stats,
            "external_test": ext_threshold_stats,
        },
        "external_test": (
            {
                "n": int(len(ext_y_true)),
                "per_class_counts": ext_class_counts or {},
            }
            if ext_y_true is not None
            else None
        ),
        "open_set": open_set_payload,
        "most_confused_pairs_test": most_confused,
        "artifacts": {
            "confusion_matrix_png": str(cm_path),
            "per_class_csv": str(per_class_path),
            "threshold_sweep_csv": str(sweep_path),
            "threshold_sweep_open_set_csv": (
                str(open_set_sweep_path) if open_set_sweep_path is not None else None
            ),
            "open_set_threshold_curve_png": (
                str(open_set_curve_path) if open_set_curve_path is not None else None
            ),
        },
    }

    metrics_path = reports_dir / "metrics.json"
    with metrics_path.open("w", encoding="utf-8") as handle:
        json.dump(metrics_payload, handle, indent=2)

    logger.info("Evaluation complete. Reports saved to %s", reports_dir)
    return metrics_payload
