"""BirdSight AI machine learning package."""

from __future__ import annotations

from birdsight_ml.config import MLConfig, load_config
from birdsight_ml.schemas import IdentifyResult, SpeciesInfo, SpeciesPrediction, load_species
from birdsight_ml.service import identify_audio, identify_image

__all__ = [
    "IdentifyResult",
    "MLConfig",
    "SpeciesInfo",
    "SpeciesPrediction",
    "identify_audio",
    "identify_image",
    "load_config",
    "load_species",
]
