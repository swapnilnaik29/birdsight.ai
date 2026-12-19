"""BioCLIP 2 embeddings, zero-shot baseline, LogisticRegression head, and ImagePredictor."""

from __future__ import annotations

import logging
import time
from collections.abc import Sequence
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, UnidentifiedImageError
from tqdm import tqdm

from birdsight_ml.config import MLConfig, load_config
from birdsight_ml.schemas import (
    IdentifyResult,
    SpeciesRegistry,
    build_identify_result,
    load_species,
    validate_media_file,
)

logger = logging.getLogger(__name__)


def _select_device() -> str:
    """Auto-select torch device in priority order: cuda > mps > cpu."""
    import torch

    if torch.cuda.is_available():
        return "cuda"
    if hasattr(torch.backends, "mps") and torch.backends.mps.is_available():
        return "mps"
    return "cpu"


class BioCLIP2Embedder:
    """Lazy-loading BioCLIP 2 image and text embedder with L2-normalized outputs."""

    def __init__(
        self,
        model_id: str = "hf-hub:imageomics/bioclip-2",
        batch_size: int = 32,
    ) -> None:
        self.model_id = model_id
        self.batch_size = batch_size
        self._model: Any = None
        self._preprocess: Any = None
        self._tokenizer: Any = None
        self._device: str = "cpu"

    def _ensure_loaded(self) -> None:
        if self._model is not None:
            return
        import open_clip

        self._device = _select_device()
        logger.info("Loading BioCLIP 2 '%s' on device '%s'", self.model_id, self._device)
        model, _, preprocess = open_clip.create_model_and_transforms(self.model_id)
        model = model.to(self._device)
        model.eval()
        self._model = model
        self._preprocess = preprocess
        self._tokenizer = open_clip.get_tokenizer(self.model_id)

    @property
    def logit_scale(self) -> float:
        """Return exponentiated CLIP logit scale (defaults to 100.0 if unavailable)."""
        self._ensure_loaded()
        scale = getattr(self._model, "logit_scale", None)
        if scale is None:
            return 100.0
        return float(scale.exp().detach().cpu().item())

    def embed_images(
        self,
        image_paths: Sequence[str | Path],
        show_progress: bool = False,
        desc: str = "Embedding images",
    ) -> tuple[np.ndarray, list[Path]]:
        """Encode valid images into L2-normalized embeddings, skipping unreadable files.

        Returns:
            Tuple of ``(embeddings_float32, valid_paths)``.
        """
        if not image_paths:
            return np.empty((0, 0), dtype=np.float32), []

        self._ensure_loaded()
        import torch
        import torch.nn.functional as F

        valid_paths: list[Path] = []
        batches: list[np.ndarray] = []

        iterator = range(0, len(image_paths), self.batch_size)
        pbar = tqdm(iterator, desc=desc, disable=not show_progress)

        with torch.no_grad():
            for start in pbar:
                chunk = image_paths[start : start + self.batch_size]
                tensors = []
                chunk_valid: list[Path] = []
                for raw_path in chunk:
                    path = Path(raw_path)
                    try:
                        with Image.open(path) as img:
                            tensors.append(self._preprocess(img.convert("RGB")))
                        chunk_valid.append(path)
                    except (UnidentifiedImageError, OSError) as exc:
                        logger.warning("Skipping unreadable image '%s': %s", path, exc)

                if not tensors:
                    continue

                batch_tensor = torch.stack(tensors).to(self._device)
                features = self._model.encode_image(batch_tensor).float()
                normalized = F.normalize(features, p=2, dim=-1)
                batches.append(normalized.cpu().numpy().astype(np.float32))
                valid_paths.extend(chunk_valid)

        if not batches:
            return np.empty((0, 0), dtype=np.float32), []
        return np.vstack(batches), valid_paths

    def embed_texts(self, texts: Sequence[str]) -> np.ndarray:
        """Encode text prompts into L2-normalized embeddings of shape ``(M, D)``."""
        if not texts:
            return np.empty((0, 0), dtype=np.float32)

        self._ensure_loaded()
        import torch
        import torch.nn.functional as F

        with torch.no_grad():
            tokens = self._tokenizer(list(texts)).to(self._device)
            features = self._model.encode_text(tokens).float()
            normalized = F.normalize(features, p=2, dim=-1)
            return normalized.cpu().numpy().astype(np.float32)


def _discover_split_images(
    split: str,
    config: MLConfig,
    registry: SpeciesRegistry,
) -> list[tuple[Path, str]]:
    """Discover ``(image_path, label)`` samples for a known or unknown dataset split."""
    is_unknown = split in {"unknown_validation", "unknown_test"}
    if split == "external_test":
        split_dir = config.external_test_dir
    elif is_unknown:
        sub = "validation" if split == "unknown_validation" else "test"
        split_dir = config.unknown_dir / sub
    else:
        split_dir = config.dataset_dir / split

    if not split_dir.is_dir():
        raise FileNotFoundError(f"Split directory not found for '{split}': {split_dir}")

    allowed_exts = {ext.lower() for ext in config.image.allowed_extensions}
    rng = np.random.default_rng(config.seed)
    samples: list[tuple[Path, str]] = []

    for subdir in sorted(split_dir.iterdir()):
        if not subdir.is_dir():
            continue
        if is_unknown:
            label = subdir.name
        else:
            species = registry.get_by_code(subdir.name)
            if species is None:
                logger.warning("Skipping folder '%s': unknown species_code", subdir.name)
                continue
            label = species.species_code

        class_files = sorted(
            p.resolve()
            for p in subdir.rglob("*")
            if p.is_file() and p.suffix.lower() in allowed_exts
        )
        if (
            split == "train"
            and config.max_train_per_class is not None
            and len(class_files) > config.max_train_per_class
        ):
            chosen_idx = sorted(
                rng.choice(len(class_files), size=config.max_train_per_class, replace=False)
            )
            class_files = [class_files[i] for i in chosen_idx]

        for path in class_files:
            samples.append((path, label))

    if not samples:
        raise ValueError(f"No valid images found in '{split_dir}'")
    return samples


def extract_embeddings(
    split: str,
    config: MLConfig | None = None,
    embedder: BioCLIP2Embedder | None = None,
) -> tuple[np.ndarray, np.ndarray, list[str]]:
    """Compute (or load cached) L2-normalized BioCLIP 2 embeddings for ``split``.

    Caches ``X``, ``y`` (``species_code`` strings), and ``paths`` to
    ``ml/data/processed/embeddings/{split}.npz``.
    """
    cfg = config or load_config()
    registry = load_species(cfg.species_path)

    cache_path = cfg.embeddings_dir / f"{split}.npz"
    limit_marker = -1 if cfg.max_train_per_class is None else int(cfg.max_train_per_class)

    if cache_path.is_file():
        with np.load(cache_path, allow_pickle=False) as cached:
            cached_limit = (
                int(cached["max_train_per_class"])
                if "max_train_per_class" in cached
                else -1
            )
            if split != "train" or cached_limit == limit_marker:
                logger.info("Reusing cached embeddings from %s", cache_path)
                return (
                    cached["X"].astype(np.float32),
                    cached["y"].astype(str),
                    cached["paths"].astype(str).tolist(),
                )
            logger.info(
                "Regenerating train cache (%s) because max_train_per_class changed (%d -> %d)",
                cache_path,
                cached_limit,
                limit_marker,
            )

    samples = _discover_split_images(split=split, config=cfg, registry=registry)
    path_to_code = {str(path): code for path, code in samples}

    active_embedder = embedder or BioCLIP2Embedder(
        model_id=cfg.image.model_id,
        batch_size=cfg.batch_size,
    )
    embeddings, valid_paths = active_embedder.embed_images(
        [path for path, _ in samples],
        show_progress=True,
        desc=f"Embed [{split}]",
    )
    if len(valid_paths) == 0:
        raise ValueError(f"All images failed to decode in split '{split}'.")

    valid_path_strs = [str(p) for p in valid_paths]
    labels = np.array([path_to_code[p] for p in valid_path_strs], dtype=str)

    cache_path.parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(
        cache_path,
        X=embeddings,
        y=labels,
        paths=np.array(valid_path_strs),
        max_train_per_class=np.array(limit_marker, dtype=np.int64),
    )
    logger.info("Saved %d embeddings to %s", len(labels), cache_path)
    return embeddings, labels, valid_path_strs


def _softmax(logits: np.ndarray) -> np.ndarray:
    shifted = logits - np.max(logits, axis=-1, keepdims=True)
    exps = np.exp(shifted)
    return exps / np.sum(exps, axis=-1, keepdims=True)


def zero_shot_predict_embeddings(
    embeddings: np.ndarray,
    config: MLConfig | None = None,
    embedder: BioCLIP2Embedder | None = None,
    text_embeddings: np.ndarray | None = None,
) -> tuple[np.ndarray, list[str], np.ndarray]:
    """Compute zero-shot probabilities over the 25 species from L2-normalized embeddings.

    Returns:
        Tuple of ``(probabilities, species_codes, text_embeddings)``.
    """
    cfg = config or load_config()
    registry = load_species(cfg.species_path)
    active_embedder = embedder or BioCLIP2Embedder(
        model_id=cfg.image.model_id,
        batch_size=cfg.batch_size,
    )

    if text_embeddings is None:
        prompts = [
            cfg.image.zero_shot_prompt_template.format(
                scientific_name=sp.scientific_name,
                common_name=sp.common_name,
                species_code=sp.species_code,
            )
            for sp in registry.entries
        ]
        text_embeddings = active_embedder.embed_texts(prompts)

    logits = active_embedder.logit_scale * (embeddings @ text_embeddings.T)
    probs = _softmax(logits).astype(np.float32)
    return probs, registry.codes, text_embeddings


def zero_shot_predict(
    image_path: str | Path,
    config: MLConfig | None = None,
    embedder: BioCLIP2Embedder | None = None,
) -> IdentifyResult:
    """Zero-shot BioCLIP 2 baseline prediction for a single image file."""
    cfg = config or load_config()
    registry = load_species(cfg.species_path)
    validated = validate_media_file(
        image_path,
        allowed_extensions=cfg.image.allowed_extensions,
        max_size_mb=cfg.image.max_image_size_mb,
        kind="image",
    )

    start = time.perf_counter()
    active_embedder = embedder or BioCLIP2Embedder(
        model_id=cfg.image.model_id,
        batch_size=cfg.batch_size,
    )
    embeddings, _ = active_embedder.embed_images([validated], show_progress=False)
    if len(embeddings) == 0:
        raise ValueError(f"Unable to decode image file: {validated}")

    probs, codes, _ = zero_shot_predict_embeddings(
        embeddings, config=cfg, embedder=active_embedder
    )
    scores = {code: float(p) for code, p in zip(codes, probs[0], strict=True)}
    latency_ms = (time.perf_counter() - start) * 1000.0
    return build_identify_result(
        registry=registry,
        scores=scores,
        source="image",
        min_confidence=cfg.image.min_confidence,
        possible_confidence=cfg.image.possible_confidence,
        no_detection_threshold=0.0,
        model_name="bioclip-2 (zero-shot)",
        latency_ms=latency_ms,
        possible_message="Possible match; try another angle to confirm.",
        uncertain_message="Not sure, try another angle",
        no_detection_message="Not sure, try another angle",
    )


def train_head(
    config: MLConfig | None = None,
    embedder: BioCLIP2Embedder | None = None,
) -> dict[str, Any]:
    """Tune C on validation log-loss, fit LogisticRegression on train only, and save joblib."""
    import joblib
    from sklearn.linear_model import LogisticRegression
    from sklearn.metrics import accuracy_score, log_loss

    cfg = config or load_config()
    registry = load_species(cfg.species_path)

    x_train, y_train_codes, _ = extract_embeddings("train", config=cfg, embedder=embedder)
    x_val, y_val_codes, _ = extract_embeddings("validation", config=cfg, embedder=embedder)

    present_codes = set(y_train_codes.tolist())
    classes = [code for code in registry.codes if code in present_codes]
    if len(classes) < 2:
        raise ValueError(f"Need at least 2 classes in training set, found {len(classes)}.")

    code_to_idx = {code: idx for idx, code in enumerate(classes)}
    y_train = np.array([code_to_idx[c] for c in y_train_codes], dtype=np.int64)

    val_mask = np.array([c in code_to_idx for c in y_val_codes], dtype=bool)
    x_val_filtered = x_val[val_mask]
    y_val = np.array([code_to_idx[c] for c in y_val_codes[val_mask]], dtype=np.int64)
    all_labels = list(range(len(classes)))

    best_c: float | None = None
    best_val_loss = float("inf")
    best_val_acc = -1.0
    best_model: LogisticRegression | None = None
    best_val_probs: np.ndarray | None = None
    c_results: list[dict[str, float]] = []

    for c_val in cfg.image.c_candidates:
        clf = LogisticRegression(
            C=float(c_val),
            max_iter=cfg.image.max_iter,
            random_state=cfg.seed,
        )
        clf.fit(x_train, y_train)
        val_probs = clf.predict_proba(x_val_filtered)
        val_preds = np.argmax(val_probs, axis=1)
        val_loss = float(log_loss(y_val, val_probs, labels=all_labels))
        val_acc = float(accuracy_score(y_val, val_preds))

        c_results.append(
            {
                "C": float(c_val),
                "val_log_loss": round(val_loss, 4),
                "val_accuracy": round(val_acc, 4),
            }
        )
        logger.info(
            "LogisticRegression C=%s -> val_log_loss=%.4f, val_accuracy=%.4f",
            c_val,
            val_loss,
            val_acc,
        )

        if (val_loss, -val_acc) < (best_val_loss, -best_val_acc):
            best_val_loss = val_loss
            best_val_acc = val_acc
            best_c = float(c_val)
            best_model = clf
            best_val_probs = val_probs

    assert best_model is not None and best_c is not None and best_val_probs is not None
    train_acc = float(accuracy_score(y_train, best_model.predict(x_train)))

    val_preds_best = np.argmax(best_val_probs, axis=1)
    val_max_probs = np.max(best_val_probs, axis=1)
    correct_mask = val_preds_best == y_val
    mean_max_prob_correct = (
        float(np.mean(val_max_probs[correct_mask])) if np.any(correct_mask) else None
    )
    mean_max_prob_incorrect = (
        float(np.mean(val_max_probs[~correct_mask])) if np.any(~correct_mask) else None
    )
    logger.info(
        "Validation mean max-probability -> correct: %s (n=%d), incorrect: %s (n=%d)",
        f"{mean_max_prob_correct:.4f}" if mean_max_prob_correct is not None else "N/A",
        int(np.sum(correct_mask)),
        f"{mean_max_prob_incorrect:.4f}" if mean_max_prob_incorrect is not None else "N/A",
        int(np.sum(~correct_mask)),
    )

    created_at = datetime.now(timezone.utc).isoformat()
    artifact = {
        "classes": classes,
        "model": best_model,
        "C": best_c,
        "embedder_id": cfg.image.model_id,
        "created_at": created_at,
    }
    output_path = cfg.model_head_path
    output_path.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump(artifact, output_path)
    logger.info("Saved image head (C=%s) to %s", best_c, output_path)

    return {
        "artifact_path": str(output_path),
        "num_classes": len(classes),
        "train_samples": int(len(y_train)),
        "validation_samples": int(len(y_val)),
        "best_C": best_c,
        "train_accuracy": round(train_acc, 4),
        "validation_accuracy": round(best_val_acc, 4),
        "validation_log_loss": round(best_val_loss, 4),
        "val_mean_max_prob_correct": (
            round(mean_max_prob_correct, 4) if mean_max_prob_correct is not None else None
        ),
        "val_mean_max_prob_incorrect": (
            round(mean_max_prob_incorrect, 4) if mean_max_prob_incorrect is not None else None
        ),
        "c_sweep": c_results,
        "created_at": created_at,
    }


class ImagePredictor:
    """Lazy-loading predictor backed by BioCLIP 2 embeddings and trained LogisticRegression."""

    def __init__(
        self,
        config: MLConfig | None = None,
        registry: SpeciesRegistry | None = None,
        embedder: BioCLIP2Embedder | None = None,
        artifact: dict[str, Any] | None = None,
    ) -> None:
        self.config = config or load_config()
        self.registry = registry or load_species(self.config.species_path)
        self._embedder = embedder
        self._artifact = artifact

    def _ensure_loaded(self) -> tuple[BioCLIP2Embedder, dict[str, Any]]:
        if self._embedder is None:
            self._embedder = BioCLIP2Embedder(
                model_id=self.config.image.model_id,
                batch_size=self.config.batch_size,
            )
        if self._artifact is None:
            import joblib

            head_path = self.config.model_head_path
            if not head_path.is_file():
                raise FileNotFoundError(
                    f"Trained image head not found at {head_path}. Run train_image.py first."
                )
            logger.info("Loading trained image head from %s", head_path)
            self._artifact = joblib.load(head_path)
        return self._embedder, self._artifact

    def predict(self, path: str | Path) -> IdentifyResult:
        """Predict bird species from an image file using BioCLIP 2 + LogisticRegression."""
        validated = validate_media_file(
            path,
            allowed_extensions=self.config.image.allowed_extensions,
            max_size_mb=self.config.image.max_image_size_mb,
            kind="image",
        )
        start = time.perf_counter()
        embedder, artifact = self._ensure_loaded()

        embeddings, valid_paths = embedder.embed_images([validated], show_progress=False)
        if not valid_paths or len(embeddings) == 0:
            raise ValueError(f"Failed to decode image file: {validated}")

        classes: list[str] = list(artifact["classes"])
        probs = artifact["model"].predict_proba(embeddings)[0]
        scores = {code: float(prob) for code, prob in zip(classes, probs, strict=True)}
        latency_ms = (time.perf_counter() - start) * 1000.0

        return build_identify_result(
            registry=self.registry,
            scores=scores,
            source="image",
            min_confidence=self.config.image.min_confidence,
            possible_confidence=self.config.image.possible_confidence,
            no_detection_threshold=0.0,
            model_name=self.config.image.model_name,
            latency_ms=latency_ms,
            possible_message="Possible match; try another angle to confirm.",
            uncertain_message="Not sure, try another angle",
            no_detection_message="Not sure, try another angle",
        )
