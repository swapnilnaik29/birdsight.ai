"""Pydantic v2 request and response schemas for the birdsight.ai API."""

from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, Field


# --- Auth ---

class SignupRequest(BaseModel):
    display_name: str = Field(..., min_length=2, max_length=60)
    email: str = Field(..., min_length=5, max_length=120)
    password: str = Field(..., min_length=8, max_length=128)


class LoginRequest(BaseModel):
    email: str = Field(..., min_length=3, max_length=120)
    password: str = Field(..., min_length=1, max_length=128)


class UserPublic(BaseModel):
    id: str
    display_name: str
    email: str
    created_at: str
    updated_at: str


class ProfileUpdateRequest(BaseModel):
    display_name: str = Field(..., min_length=2, max_length=60)


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserPublic


# --- Species Catalogue ---

class SpeciesItem(BaseModel):
    model_index: int
    species_code: str
    common_name: str
    scientific_name: str
    sensitive: bool
    birds525_label: str | None = None
    audio_supported: bool
    birdnet_label: str | None = None
    description: str
    habitat: str
    origin: str = ""
    migration: str = ""
    content_status: str
    image_url: str | None = None
    discovered: bool = False
    discovered_at: str | None = None
    discovery_source: str | None = None


class SpeciesCatalogResponse(BaseModel):
    total: int
    discovered_count: int
    species: list[SpeciesItem]


# --- Birddex Collection ---

class DiscoveryCreateRequest(BaseModel):
    species_code: str = Field(..., min_length=1, max_length=80)
    # Species can only be added to Birddex from a real photo or audio identification.
    source: Literal["image", "audio"]
    confidence: float | None = Field(default=None, ge=0.0, le=1.0)
    notes: str | None = Field(default=None, max_length=500)


class DiscoveryItem(BaseModel):
    species_code: str
    common_name: str
    scientific_name: str
    sensitive: bool
    source: str
    confidence: float | None = None
    notes: str | None = None
    discovered_at: str


class BirddexResponse(BaseModel):
    total_species: int
    discovered_count: int
    progress_ratio: float
    discoveries: list[DiscoveryItem]
    newly_awarded_badges: list[dict[str, Any]] = Field(default_factory=list)


# --- ML Identification ---

class PredictionCandidate(BaseModel):
    species_code: str | None = None
    common_name: str
    scientific_name: str
    confidence: float = Field(..., ge=0.0, le=1.0)
    sensitive: bool = False
    in_collection: bool = True
    time_window_s: list[float] | None = None
    image_url: str | None = None


class IdentifyImageResponse(BaseModel):
    source: Literal["image"] = "image"
    top1: PredictionCandidate | None = None
    top3: list[PredictionCandidate] = Field(default_factory=list)
    confidence: float = Field(default=0.0, ge=0.0, le=1.0)
    status: Literal["confident", "uncertain", "no_detection"]
    confidence_tier: Literal["confident", "possible_match", "not_sure"]
    verified: bool = False
    sensitive: bool = False
    model_name: str
    latency_ms: float
    message: str | None = None


class IdentifyAudioResponse(BaseModel):
    source: Literal["audio"] = "audio"
    candidates: list[PredictionCandidate] = Field(default_factory=list)
    top1: PredictionCandidate | None = None
    confidence: float = Field(default=0.0, ge=0.0, le=1.0)
    status: Literal["confident", "uncertain", "no_detection"]
    confidence_tier: Literal["confident", "possible_match", "not_sure"]
    verified: bool = False
    sensitive: bool = False
    model_name: str
    latency_ms: float
    message: str | None = None
    details: dict[str, Any] | None = None
    newly_awarded_badges: list[dict[str, Any]] = Field(default_factory=list)


# --- Sightings ---

class SightingCreateRequest(BaseModel):
    species_code: str = Field(..., min_length=1, max_length=80)
    # Sightings submitted through the API must originate from an image or audio identification.
    source: Literal["image_ai", "audio_ai"]
    confidence: float | None = Field(default=None, ge=0.0, le=1.0)
    observed_at: str | None = None
    # Approximate GPS location is required when recording a sighting.
    latitude: float = Field(..., ge=-90.0, le=90.0)
    longitude: float = Field(..., ge=-180.0, le=180.0)
    # Area name is optional.
    location_label: str = Field(default="", max_length=120)
    habitat_tag: str | None = Field(default=None, max_length=60)
    notes: str | None = Field(default=None, max_length=500)


class SightingPublic(BaseModel):
    id: str
    species_code: str
    common_name: str
    scientific_name: str
    source: str
    verification_status: str
    confidence: float | None = None
    observed_at: str
    created_at: str
    approx_latitude: float | None = None
    approx_longitude: float | None = None
    location_label: str
    habitat_tag: str | None = None
    notes: str | None = None
    is_sensitive: bool
    location_suppressed: bool = False
    public_after: str
    is_delayed: bool = False
    image_url: str | None = None


class SightingCreateResponse(BaseModel):
    sighting: SightingPublic
    newly_awarded_badges: list[dict[str, Any]] = Field(default_factory=list)


# --- Badges & Profile ---

class BadgeItem(BaseModel):
    code: str
    title: str
    description: str
    icon_key: str
    category: str
    threshold: int
    current_value: int
    earned: bool
    awarded_at: str | None = None


class ProfileResponse(BaseModel):
    user: UserPublic
    birddex_discovered: int
    birddex_total: int
    sightings_submitted: int
    hear_sessions_count: int
    badges_earned: int
    badges_total: int
    badges: list[BadgeItem]
    recent_sightings: list[SightingPublic]
