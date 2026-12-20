"""Birddex personal collection routes (user-scoped, persisted in SQLite)."""

from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status

from app.badges import evaluate_and_award_badges
from app.database import db_session
from app.deps import get_current_user
from app.schemas import BirddexResponse, DiscoveryCreateRequest, DiscoveryItem
from app.species_catalog import get_species, get_species_map, load_species_catalog

router = APIRouter(prefix="/api/v1/birddex", tags=["birddex"])


def _build_birddex_response(
    conn, user_id: str, newly_awarded: list[dict] | None = None
) -> BirddexResponse:
    total = len(load_species_catalog())
    species_map = get_species_map()
    rows = conn.execute(
        """
        SELECT species_code, source, confidence, notes, discovered_at
        FROM discoveries
        WHERE user_id = ?
        ORDER BY discovered_at DESC
        """,
        (user_id,),
    ).fetchall()

    discoveries: list[DiscoveryItem] = []
    for row in rows:
        rec = species_map.get(row["species_code"])
        if rec is None:
            continue
        discoveries.append(
            DiscoveryItem(
                species_code=rec.species_code,
                common_name=rec.common_name,
                scientific_name=rec.scientific_name,
                sensitive=rec.sensitive,
                source=row["source"],
                confidence=row["confidence"],
                notes=row["notes"],
                discovered_at=row["discovered_at"],
            )
        )

    count = len(discoveries)
    ratio = round(count / total, 4) if total > 0 else 0.0
    return BirddexResponse(
        total_species=total,
        discovered_count=count,
        progress_ratio=ratio,
        discoveries=discoveries,
        newly_awarded_badges=newly_awarded or [],
    )


@router.get("", response_model=BirddexResponse)
def get_birddex(current_user: dict = Depends(get_current_user)) -> BirddexResponse:
    with db_session() as conn:
        return _build_birddex_response(conn, current_user["id"])


@router.post("/discoveries", response_model=BirddexResponse, status_code=status.HTTP_201_CREATED)
def add_discovery(
    payload: DiscoveryCreateRequest,
    current_user: dict = Depends(get_current_user),
) -> BirddexResponse:
    rec = get_species(payload.species_code)
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Species '{payload.species_code}' is not in the 25 supported species list.",
        )

    now = datetime.now(timezone.utc).isoformat()
    with db_session() as conn:
        conn.execute(
            """
            INSERT INTO discoveries (user_id, species_code, source, confidence, notes, discovered_at)
            VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(user_id, species_code) DO UPDATE SET
                notes = COALESCE(excluded.notes, discoveries.notes)
            """,
            (
                current_user["id"],
                rec.species_code,
                payload.source,
                payload.confidence,
                payload.notes.strip() if payload.notes else None,
                now,
            ),
        )
        newly_awarded = evaluate_and_award_badges(conn, current_user["id"])
        return _build_birddex_response(conn, current_user["id"], newly_awarded)


@router.delete("/discoveries/{species_code}", response_model=BirddexResponse)
def remove_discovery(
    species_code: str,
    current_user: dict = Depends(get_current_user),
) -> BirddexResponse:
    with db_session() as conn:
        cursor = conn.execute(
            "DELETE FROM discoveries WHERE user_id = ? AND species_code = ?",
            (current_user["id"], species_code.strip()),
        )
        if cursor.rowcount == 0:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Discovery not found in your Birddex.",
            )
        return _build_birddex_response(conn, current_user["id"])
