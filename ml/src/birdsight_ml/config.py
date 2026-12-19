"""Typed YAML configuration loader and persistence helpers for ``ml/configs/config.yaml``."""

from __future__ import annotations

from pathlib import Path
from typing import Any

import yaml
from pydantic import BaseModel, Field

ML_ROOT = Path(__file__).resolve().parents[2]
REPO_ROOT = ML_ROOT.parent
DEFAULT_CONFIG_PATH = ML_ROOT / "configs" / "config.yaml"


class ImageSettings(BaseModel):
    """BioCLIP 2 and LogisticRegression head settings."""

    model_id: str = "hf-hub:imageomics/bioclip-2"
    model_name: str = "bioclip-2 + logreg"
    min_confidence: float = Field(default=0.95, ge=0.0, le=1.0)
    possible_confidence: float = Field(default=0.60, ge=0.0, le=1.0)
    c_candidates: list[float] = Field(
        default_factory=lambda: [1.0, 5.0, 20.0, 100.0, 500.0, 1000.0]
    )
    max_iter: int = Field(default=2000, ge=100)
    zero_shot_prompt_template: str = "a photo of {scientific_name}"
    max_image_size_mb: float = Field(default=20.0, gt=0.0)
    allowed_extensions: list[str] = Field(
        default_factory=lambda: [".jpg", ".jpeg", ".png", ".webp"]
    )


class AudioSettings(BaseModel):
    """BirdNET 3.0 audio identification settings."""

    model_name: str = "birdnet-3.0-onnx"
    open_set: bool = True
    min_confidence: float = Field(default=0.5, ge=0.0, le=1.0)
    possible_confidence: float = Field(default=0.2, ge=0.0, le=1.0)
    max_duration_s: float = Field(default=60.0, gt=0.0)
    max_audio_size_mb: float = Field(default=50.0, gt=0.0)
    use_geo_filter: bool = False
    default_lat: float | None = 20.5937
    default_lon: float | None = 78.9629
    default_week: int | None = None
    geo_min_confidence: float = Field(default=0.03, ge=0.0, le=1.0)
    direct_extensions: list[str] = Field(
        default_factory=lambda: [".wav", ".mp3", ".ogg", ".flac"]
    )
    ffmpeg_extensions: list[str] = Field(
        default_factory=lambda: [".m4a", ".aac", ".webm", ".3gp"]
    )


class PathsSettings(BaseModel):
    """Configured paths relative to repo root (or ``ml/`` root)."""

    species_file: str = "ml/configs/species.yaml"
    audio_map_file: str = "ml/configs/audio_species_map.yaml"
    data_dir: str = "ml/data/processed/birds525"
    fallback_data_dir: str = "ml/data/processed"
    external_test_dir: str = "ml/data/external_test"
    unknown_dir: str = "ml/data/unknown"
    embeddings_dir: str = "ml/data/processed/embeddings"
    model_head_path: str = "ml/models/image_head.joblib"
    reports_dir: str = "ml/reports"


class MLConfig(BaseModel):
    """Top-level configuration loaded from ``ml/configs/config.yaml``."""

    seed: int = 42
    batch_size: int = Field(default=32, ge=1)
    max_train_per_class: int | None = Field(default=60, ge=1)
    image: ImageSettings = Field(default_factory=ImageSettings)
    audio: AudioSettings = Field(default_factory=AudioSettings)
    paths: PathsSettings = Field(default_factory=PathsSettings)
    config_path: Path = Field(default=DEFAULT_CONFIG_PATH, exclude=True)

    def resolve_path(self, raw: str | Path) -> Path:
        """Resolve a path relative to repo root (or ``ml/`` root if not prefixed)."""
        p = Path(raw)
        if p.is_absolute():
            return p
        repo_candidate = (REPO_ROOT / p).resolve()
        if repo_candidate.exists() or str(p).replace("\\", "/").startswith("ml/"):
            return repo_candidate
        return (ML_ROOT / p).resolve()

    @property
    def species_path(self) -> Path:
        return self.resolve_path(self.paths.species_file)

    @property
    def audio_map_path(self) -> Path:
        return self.resolve_path(self.paths.audio_map_file)

    @property
    def dataset_dir(self) -> Path:
        """Use ``birds525`` subfolder if present, otherwise fall back to ``data/processed``."""
        primary = self.resolve_path(self.paths.data_dir)
        if primary.is_dir():
            return primary
        return self.resolve_path(self.paths.fallback_data_dir)

    @property
    def external_test_dir(self) -> Path:
        return self.resolve_path(self.paths.external_test_dir)

    @property
    def unknown_dir(self) -> Path:
        return self.resolve_path(self.paths.unknown_dir)

    @property
    def embeddings_dir(self) -> Path:
        return self.resolve_path(self.paths.embeddings_dir)

    @property
    def model_head_path(self) -> Path:
        return self.resolve_path(self.paths.model_head_path)

    @property
    def reports_dir(self) -> Path:
        return self.resolve_path(self.paths.reports_dir)


def load_config(config_path: str | Path | None = None) -> MLConfig:
    """Load ``ml/configs/config.yaml`` into a validated ``MLConfig``."""
    path = Path(config_path).resolve() if config_path is not None else DEFAULT_CONFIG_PATH
    if not path.is_file():
        raise FileNotFoundError(f"Config file not found: {path}")
    with path.open("r", encoding="utf-8") as handle:
        raw: dict[str, Any] = yaml.safe_load(handle) or {}
    raw["config_path"] = path
    return MLConfig.model_validate(raw)


def update_image_min_confidence(threshold: float, config_path: str | Path | None = None) -> Path:
    """Persist ``image.min_confidence`` to ``ml/configs/config.yaml``."""
    path = Path(config_path).resolve() if config_path is not None else DEFAULT_CONFIG_PATH
    with path.open("r", encoding="utf-8") as handle:
        raw: dict[str, Any] = yaml.safe_load(handle) or {}
    raw.setdefault("image", {})["min_confidence"] = round(float(threshold), 4)
    with path.open("w", encoding="utf-8") as handle:
        yaml.safe_dump(raw, handle, sort_keys=False)
    return path
