"""Community and personal sightings routes with privacy safeguards."""

from __future__ import annotations

import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.badges import evaluate_and_award_badges
from app.database import db_session
from app.deps import get_current_user
from app.privacy import is_sighting_delayed, sanitize_sighting_location
from app.schemas import SightingCreateRequest, SightingCreateResponse, SightingPublic
from app.species_catalog import get_species, get_species_image_url, get_species_map

router = APIRouter(prefix="/api/v1/sightings", tags=["sightings"])


def _row_to_public(row, species_map: dict, *, mask_sensitive: bool = True) -> SightingPublic:
    rec = species_map.get(row["species_code"])
    common_name = rec.common_name if rec else row["species_code"]
    scientific_name = rec.scientific_name if rec else ""
    is_sensitive = bool(row["is_sensitive"])
    suppressed = is_sensitive and mask_sensitive

    return SightingPublic(
        id=row["id"],
        species_code=row["species_code"],
        common_name=common_name,
        scientific_name=scientific_name,
        source=row["source"],
        verification_status=row["verification_status"],
        confidence=row["confidence"],
        observed_at=row["observed_at"],
        created_at=row["created_at"],
        approx_latitude=None if suppressed else row["approx_latitude"],
        approx_longitude=None if suppressed else row["approx_longitude"],
        location_label=(
            "Region protected (sensitive species)" if suppressed else row["location_label"]
        ),
        habitat_tag=row["habitat_tag"],
        notes=row["notes"],
        is_sensitive=is_sensitive,
        location_suppressed=suppressed,
        public_after=row["public_after"],
        is_delayed=is_sighting_delayed(row["public_after"]),
        image_url=get_species_image_url(row["species_code"]),
    )


@router.get("", response_model=list[SightingPublic])
def list_community_sightings(
    species_code: str | None = Query(default=None, max_length=80),
    limit: int = Query(default=150, ge=1, le=300),
) -> list[SightingPublic]:
    """Return recent community sightings anonymously with privacy safeguards.

    Never exposes spotter identity (user_id, email, or display_name).
    Sensitive species sightings are delayed until ``public_after`` and never
    expose exact coordinates.
    """
    now_iso = datetime.now(timezone.utc).isoformat()
    species_map = get_species_map()
    with db_session() as conn:
        if species_code:
            rows = conn.execute(
                """
                SELECT * FROM sightings
                WHERE species_code = ? AND public_after <= ?
                ORDER BY observed_at DESC
                LIMIT ?
                """,
                (species_code.strip(), now_iso, limit),
            ).fetchall()
        else:
            rows = conn.execute(
                """
                SELECT * FROM sightings
                WHERE public_after <= ?
                ORDER BY observed_at DESC
                LIMIT ?
                """,
                (now_iso, limit),
            ).fetchall()
    return [_row_to_public(r, species_map, mask_sensitive=True) for r in rows]


@router.get("/mine", response_model=list[SightingPublic])
def list_my_sightings(
    current_user: dict = Depends(get_current_user),
) -> list[SightingPublic]:
    """Return the authenticated user's own submitted sightings (including delayed ones)."""
    species_map = get_species_map()
    with db_session() as conn:
        rows = conn.execute(
            """
            SELECT * FROM sightings
            WHERE user_id = ?
            ORDER BY observed_at DESC
            LIMIT 100
            """,
            (current_user["id"],),
        ).fetchall()
    return [_row_to_public(r, species_map, mask_sensitive=True) for r in rows]


@router.post("", response_model=SightingCreateResponse, status_code=status.HTTP_201_CREATED)
def create_sighting(
    payload: SightingCreateRequest,
    current_user: dict = Depends(get_current_user),
) -> SightingCreateResponse:
    """Submit a deliberate sighting with approximate public coordinates."""
    rec = get_species(payload.species_code)
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Species '{payload.species_code}' is not in the 25 supported species list.",
        )

    now = datetime.now(timezone.utc).isoformat()
    observed_at = payload.observed_at.strip() if payload.observed_at else now
    label_input = payload.location_label.strip() or (
        f"Near {payload.latitude:.2f}°N, {payload.longitude:.2f}°E"
    )
    safe = sanitize_sighting_location(
        latitude=payload.latitude,
        longitude=payload.longitude,
        location_label=label_input,
        is_sensitive=rec.sensitive,
        observed_at_iso=observed_at,
    )

    verification_status = (
        "ai_prediction" if payload.source in {"image_ai", "audio_ai"} else "community_unverified"
    )
    sighting_id = str(uuid.uuid4())
    species_map = get_species_map()

    with db_session() as conn:
        conn.execute(
            """
            INSERT INTO sightings (
                id, user_id, species_code, source, verification_status,
                confidence, observed_at, created_at,
                latitude, longitude, approx_latitude, approx_longitude,
                location_label, habitat_tag, notes, is_sensitive, public_after
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                sighting_id,
                current_user["id"],
                rec.species_code,
                payload.source,
                verification_status,
                payload.confidence,
                observed_at,
                now,
                payload.latitude,
                payload.longitude,
                safe["approx_latitude"],
                safe["approx_longitude"],
                safe["public_label"],
                payload.habitat_tag.strip() if payload.habitat_tag else None,
                payload.notes.strip() if payload.notes else None,
                1 if rec.sensitive else 0,
                safe["public_after"],
            ),
        )
        newly_awarded = evaluate_and_award_badges(conn, current_user["id"])
        row = conn.execute("SELECT * FROM sightings WHERE id = ?", (sighting_id,)).fetchone()

    return SightingCreateResponse(
        sighting=_row_to_public(row, species_map, mask_sensitive=True),
        newly_awarded_badges=newly_awarded,
    )
