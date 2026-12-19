"""Facade functions for lazy-loaded image and audio bird identification."""

from __future__ import annotations

from pathlib import Path

from birdsight_ml.audio import AudioPredictor
from birdsight_ml.config import MLConfig
from birdsight_ml.image import ImagePredictor
from birdsight_ml.schemas import IdentifyResult

_IMAGE_PREDICTOR: ImagePredictor | None = None
_AUDIO_PREDICTOR: AudioPredictor | None = None


def reset_cache() -> None:
    """Clear singleton predictors cached in this process."""
    global _IMAGE_PREDICTOR, _AUDIO_PREDICTOR
    _IMAGE_PREDICTOR = None
    _AUDIO_PREDICTOR = None


def identify_image(path: str | Path, config: MLConfig | None = None) -> IdentifyResult:
    """Identify a bird species from an image using a singleton ``ImagePredictor``."""
    global _IMAGE_PREDICTOR
    if config is not None:
        return ImagePredictor(config=config).predict(path)
    if _IMAGE_PREDICTOR is None:
        _IMAGE_PREDICTOR = ImagePredictor()
    return _IMAGE_PREDICTOR.predict(path)


def identify_audio(path: str | Path, config: MLConfig | None = None) -> IdentifyResult:
    """Identify a bird species from an audio recording using a singleton ``AudioPredictor``."""
    global _AUDIO_PREDICTOR
    if config is not None:
        return AudioPredictor(config=config).predict(path)
    if _AUDIO_PREDICTOR is None:
        _AUDIO_PREDICTOR = AudioPredictor()
    return _AUDIO_PREDICTOR.predict(path)
