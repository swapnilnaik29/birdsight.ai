"""Pydantic v2 schemas, species registry loader, and shared validation helpers."""

from __future__ import annotations

from collections.abc import Mapping, Sequence
from pathlib import Path
from typing import Any, Literal

import yaml
from pydantic import BaseModel, Field, model_validator

ML_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SPECIES_PATH = ML_ROOT / "configs" / "species.yaml"
DEFAULT_DATA_DIR = ML_ROOT / "data"
DEFAULT_MODELS_DIR = ML_ROOT / "models"
DEFAULT_REPORTS_DIR = ML_ROOT / "reports"
DEFAULT_SEED = 42

PredictionSource = Literal["image", "audio"]
PredictionStatus = Literal["confident", "uncertain", "no_detection"]
ConfidenceTier = Literal["confident", "possible_match", "not_sure"]


class SpeciesInfo(BaseModel):
    """Single target species entry loaded from ``configs/species.yaml``."""

    species_code: str = Field(..., min_length=1)
    common_name: str = Field(..., min_length=1)
    scientific_name: str = Field(..., min_length=1)
    sensitive: bool = False
    birds525_label: str | None = None


class SpeciesPrediction(BaseModel):
    """Single species prediction with confidence score."""

    species_code: str | None = Field(default=None)
    common_name: str = Field(..., min_length=1)
    scientific_name: str = Field(..., min_length=1)
    confidence: float = Field(..., ge=0.0, le=1.0)
    sensitive: bool = False
    in_collection: bool = True


class IdentifyResult(BaseModel):
    """Standardized output returned by ``identify_image`` and ``identify_audio``."""

    source: PredictionSource
    top1: SpeciesPrediction | None = None
    top3: list[SpeciesPrediction] = Field(default_factory=list, max_length=3)
    confidence: float = Field(default=0.0, ge=0.0, le=1.0)
    status: PredictionStatus
    confidence_tier: ConfidenceTier = "not_sure"
    verified: bool = False
    sensitive: bool = False
    model_name: str = Field(..., min_length=1)
    latency_ms: float = Field(..., ge=0.0)
    message: str | None = None
    details: dict[str, Any] | None = None

    @model_validator(mode="after")
    def _sync_fields(self) -> IdentifyResult:
        """Keep top-level confidence and sensitive flags consistent with predictions."""
        if self.top1 is not None:
            self.confidence = self.top1.confidence
        if (self.top1 and self.top1.sensitive) or any(p.sensitive for p in self.top3):
            self.sensitive = True
        return self


def _normalize(text: str) -> str:
    return " ".join(text.replace("_", " ").strip().lower().split())


class SpeciesRegistry:
    """Lookup index over the 20 target species in ``species.yaml``."""

    def __init__(self, entries: list[SpeciesInfo]) -> None:
        if not entries:
            raise ValueError("Species list in species.yaml cannot be empty.")
        self.entries = entries
        self._by_code = {e.species_code.strip().lower(): e for e in entries}
        self._by_scientific = {_normalize(e.scientific_name): e for e in entries}
        self._by_common = {_normalize(e.common_name): e for e in entries}
        if len(self._by_code) != len(entries):
            raise ValueError("Duplicate species_code found in species.yaml.")

    @property
    def codes(self) -> list[str]:
        """Return canonical species codes in config order."""
        return [e.species_code for e in self.entries]

    def get_by_code(self, code: str) -> SpeciesInfo | None:
        """Look up species metadata by ``species_code``."""
        return self._by_code.get(code.strip().lower())

    def resolve_label(self, label: str) -> SpeciesInfo | None:
        """Match a BirdNET label (``'Scientific_Common'`` or single name) to target species."""
        cleaned = label.strip()
        if not cleaned:
            return None
        if "_" in cleaned:
            sci, common = cleaned.split("_", 1)
            match = self._by_scientific.get(_normalize(sci)) or self._by_common.get(
                _normalize(common)
            )
            if match is not None:
                return match
        key = _normalize(cleaned)
        return (
            self._by_scientific.get(key)
            or self._by_common.get(key)
            or self._by_code.get(cleaned.lower())
        )


def load_species(path: str | Path = DEFAULT_SPECIES_PATH) -> SpeciesRegistry:
    """Load target species from YAML into a ``SpeciesRegistry``."""
    yaml_path = Path(path)
    if not yaml_path.is_file():
        raise FileNotFoundError(f"Species file not found: {yaml_path}")
    with yaml_path.open("r", encoding="utf-8") as handle:
        data = yaml.safe_load(handle) or {}
    entries = [SpeciesInfo.model_validate(item) for item in data.get("species", [])]
    return SpeciesRegistry(entries)


def validate_media_file(
    path: str | Path,
    allowed_extensions: Sequence[str],
    max_size_mb: float,
    kind: str,
) -> Path:
    """Validate that an input media file exists, is non-empty, and matches extension/size limits."""
    file_path = Path(path)
    if not file_path.is_file():
        raise FileNotFoundError(f"{kind.capitalize()} file not found: {file_path}")
    suffix = file_path.suffix.lower()
    allowed = {ext.lower() for ext in allowed_extensions}
    if suffix not in allowed:
        raise ValueError(f"Unsupported {kind} extension '{suffix}'. Allowed: {sorted(allowed)}")
    size_bytes = file_path.stat().st_size
    if size_bytes == 0:
        raise ValueError(f"{kind.capitalize()} file is empty: {file_path}")
    if size_bytes > max_size_mb * 1024 * 1024:
        raise ValueError(f"{kind.capitalize()} file exceeds {max_size_mb} MB limit: {file_path}")
    return file_path.resolve()


def classify_confidence_tier(
    confidence: float,
    confident_threshold: float,
    possible_threshold: float,
) -> ConfidenceTier:
    """Map a confidence score to app display tier: confident, possible_match, or not_sure."""
    if confidence >= confident_threshold:
        return "confident"
    if confidence >= possible_threshold:
        return "possible_match"
    return "not_sure"


def build_identify_result(
    *,
    registry: SpeciesRegistry,
    scores: Mapping[str, float],
    source: PredictionSource,
    min_confidence: float,
    possible_confidence: float = 0.0,
    no_detection_threshold: float,
    model_name: str,
    latency_ms: float,
    possible_message: str = "Possible match; try another angle to confirm.",
    uncertain_message: str,
    no_detection_message: str,
) -> IdentifyResult:
    """Rank species scores and apply thresholds to construct an ``IdentifyResult``."""
    ranked = sorted(
        (
            (code, max(0.0, min(1.0, float(score))))
            for code, score in scores.items()
            if registry.get_by_code(code) is not None and float(score) > 0.0
        ),
        key=lambda item: (-item[1], item[0]),
    )

    if not ranked or ranked[0][1] < no_detection_threshold:
        return IdentifyResult(
            source=source,
            top1=None,
            top3=[],
            confidence=0.0,
            status="no_detection",
            confidence_tier="not_sure",
            verified=False,
            sensitive=False,
            model_name=model_name,
            latency_ms=round(max(0.0, latency_ms), 3),
            message=no_detection_message,
        )

    top3: list[SpeciesPrediction] = []
    for code, score in ranked[:3]:
        info = registry.get_by_code(code)
        assert info is not None
        top3.append(
            SpeciesPrediction(
                species_code=info.species_code,
                common_name=info.common_name,
                scientific_name=info.scientific_name,
                confidence=round(score, 6),
                sensitive=info.sensitive,
            )
        )

    top1 = top3[0]
    tier = classify_confidence_tier(top1.confidence, min_confidence, possible_confidence)
    if tier == "confident":
        status: PredictionStatus = "confident"
        message: str | None = None
    elif tier == "possible_match":
        status = "uncertain"
        message = possible_message
    else:
        status = "uncertain"
        message = uncertain_message

    return IdentifyResult(
        source=source,
        top1=top1,
        top3=top3,
        confidence=top1.confidence,
        status=status,
        confidence_tier=tier,
        verified=False,
        sensitive=any(pred.sensitive for pred in top3),
        model_name=model_name,
        latency_ms=round(max(0.0, latency_ms), 3),
        message=message,
    )
