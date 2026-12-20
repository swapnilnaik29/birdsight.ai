"""Authenticated user profile, badges, and progress routes."""

from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status

from app.badges import evaluate_and_award_badges, get_user_badges
from app.database import db_session
from app.deps import get_current_user
from app.routers.sightings import _row_to_public
from app.schemas import BadgeItem, ProfileResponse, ProfileUpdateRequest, UserPublic
from app.species_catalog import get_species_map, load_species_catalog

router = APIRouter(prefix="/api/v1/profile", tags=["profile"])


@router.get("", response_model=ProfileResponse)
def get_profile(current_user: dict = Depends(get_current_user)) -> ProfileResponse:
    user_id = current_user["id"]
    total_species = len(load_species_catalog())
    species_map = get_species_map()

    with db_session() as conn:
        evaluate_and_award_badges(conn, user_id)
        badges_raw = get_user_badges(conn, user_id)
        discovered_count = conn.execute(
            "SELECT COUNT(*) FROM discoveries WHERE user_id = ?", (user_id,)
        ).fetchone()[0]
        sightings_count = conn.execute(
            "SELECT COUNT(*) FROM sightings WHERE user_id = ?", (user_id,)
        ).fetchone()[0]
        hear_count = conn.execute(
            "SELECT COUNT(*) FROM hear_sessions WHERE user_id = ?", (user_id,)
        ).fetchone()[0]
        recent_rows = conn.execute(
            """
            SELECT * FROM sightings
            WHERE user_id = ?
            ORDER BY observed_at DESC
            LIMIT 10
            """,
            (user_id,),
        ).fetchall()

    badges = [BadgeItem(**b) for b in badges_raw]
    earned_count = sum(1 for b in badges if b.earned)
    recent_sightings = [_row_to_public(r, species_map, mask_sensitive=True) for r in recent_rows]

    return ProfileResponse(
        user=UserPublic(**current_user),
        birddex_discovered=int(discovered_count),
        birddex_total=total_species,
        sightings_submitted=int(sightings_count),
        hear_sessions_count=int(hear_count),
        badges_earned=earned_count,
        badges_total=len(badges),
        badges=badges,
        recent_sightings=recent_sightings,
    )


@router.patch("", response_model=UserPublic)
def update_profile(
    payload: ProfileUpdateRequest,
    current_user: dict = Depends(get_current_user),
) -> UserPublic:
    new_name = payload.display_name.strip()
    if len(new_name) < 2:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Display name must be at least 2 characters.",
        )
    now = datetime.now(timezone.utc).isoformat()
    with db_session() as conn:
        conn.execute(
            "UPDATE users SET display_name = ?, updated_at = ? WHERE id = ?",
            (new_name, now, current_user["id"]),
        )
        row = conn.execute(
            "SELECT id, display_name, email, created_at, updated_at FROM users WHERE id = ?",
            (current_user["id"],),
        ).fetchone()
    return UserPublic(**dict(row))
