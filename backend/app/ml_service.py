"""Clean inference integration boundary around the existing ml/ (birdsight_ml) package."""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path
from typing import Any

from app.config import settings


def _ensure_ml_path() -> None:
    ml_src = str((settings.ml_dir / "src").resolve())
    if ml_src not in sys.path:
        sys.path.insert(0, ml_src)


def _has_module(name: str) -> bool:
    return importlib.util.find_spec(name) is not None


class MLUnavailableError(RuntimeError):
    """Raised when a requested ML model artifact or runtime dependency is not available."""


def get_ml_status() -> dict[str, Any]:
    """Report honest readiness of image and audio pipelines without downloading models."""
    image_head_exists = settings.image_head_path.is_file()
    has_open_clip = _has_module("open_clip")
    has_torch = _has_module("torch")
    has_sklearn = _has_module("sklearn")
    has_birdnet = _has_module("birdnet")
    has_soundfile = _has_module("soundfile")
    audio_map_exists = settings.audio_map_yaml_path.is_file()

    image_missing: list[str] = []
    if not image_head_exists:
        image_missing.append(f"model artifact {settings.image_head_path.name} (run ml/scripts/train_image.py)")
    if not has_open_clip:
        image_missing.append("Python package 'open_clip_torch'")
    if not has_torch:
        image_missing.append("Python package 'torch'")
    if not has_sklearn:
        image_missing.append("Python package 'scikit-learn'")

    audio_missing: list[str] = []
    if not audio_map_exists:
        audio_missing.append("ml/configs/audio_species_map.yaml (run ml/scripts/build_audio_map.py)")
    if not has_birdnet:
        audio_missing.append("Python package 'birdnet>=0.2.0'")
    if not has_soundfile:
        audio_missing.append("Python package 'soundfile'")

    return {
        "image": {
            "ready": len(image_missing) == 0,
            "model_name": "bioclip-2 + logreg",
            "artifact_present": image_head_exists,
            "missing": image_missing,
        },
        "audio": {
            "ready": len(audio_missing) == 0,
            "model_name": "birdnet-3.0-onnx",
            "audio_map_present": audio_map_exists,
            "missing": audio_missing,
        },
    }


def run_image_inference(image_path: Path) -> dict[str, Any]:
    """Run image classification via birdsight_ml.service.identify_image.

    Raises MLUnavailableError when the trained artifact or dependencies are absent.
    """
    status = get_ml_status()["image"]
    if not status["ready"]:
        missing_str = "; ".join(status["missing"])
        raise MLUnavailableError(
            f"Image model is not ready on this server. Missing: {missing_str}."
        )

    _ensure_ml_path()
    from birdsight_ml.service import identify_image

    result = identify_image(image_path)
    return result.model_dump()


def run_audio_inference(audio_path: Path) -> dict[str, Any]:
    """Run audio classification via birdsight_ml.service.identify_audio.

    Raises MLUnavailableError when BirdNET runtime dependencies are absent.
    """
    status = get_ml_status()["audio"]
    if not status["ready"]:
        missing_str = "; ".join(status["missing"])
        raise MLUnavailableError(
            f"Audio model (BirdNET 3.0) is not ready on this server. Missing: {missing_str}."
        )

    _ensure_ml_path()
    from birdsight_ml.service import identify_audio

    result = identify_audio(audio_path)
    return result.model_dump()
