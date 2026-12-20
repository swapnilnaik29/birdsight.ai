"""Species catalogue routes serving the exact 25 ML-supported species."""

from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import FileResponse

from app.database import db_session
from app.deps import get_optional_user
from app.schemas import SpeciesCatalogResponse, SpeciesItem
from app.species_catalog import find_species_image_path, get_species, load_species_catalog

router = APIRouter(prefix="/api/v1/species", tags=["species"])


@router.get("", response_model=SpeciesCatalogResponse)
def list_species(
    q: str | None = Query(default=None, max_length=80),
    sensitive_only: bool = Query(default=False),
    audio_supported_only: bool = Query(default=False),
    current_user: dict | None = Depends(get_optional_user),
) -> SpeciesCatalogResponse:
    catalog = load_species_catalog()
    discovered_map: dict[str, tuple[str, str]] = {}

    if current_user is not None:
        with db_session() as conn:
            rows = conn.execute(
                "SELECT species_code, discovered_at, source FROM discoveries WHERE user_id = ?",
                (current_user["id"],),
            ).fetchall()
            for r in rows:
                discovered_map[r["species_code"]] = (r["discovered_at"], r["source"])

    needle = q.strip().lower() if q else ""
    items: list[SpeciesItem] = []
    for rec in catalog:
        if sensitive_only and not rec.sensitive:
            continue
        if audio_supported_only and not rec.audio_supported:
            continue
        if needle and (
            needle not in rec.common_name.lower()
            and needle not in rec.scientific_name.lower()
            and needle not in rec.species_code.lower()
        ):
            continue

        disc = discovered_map.get(rec.species_code)
        items.append(
            SpeciesItem(
                **rec.to_dict(),
                discovered=disc is not None,
                discovered_at=disc[0] if disc else None,
                discovery_source=disc[1] if disc else None,
            )
        )

    return SpeciesCatalogResponse(
        total=len(catalog),
        discovered_count=len(discovered_map),
        species=items,
    )


@router.get("/{species_code}", response_model=SpeciesItem)
def get_species_detail(
    species_code: str,
    current_user: dict | None = Depends(get_optional_user),
) -> SpeciesItem:
    rec = get_species(species_code)
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Species '{species_code}' is not in the 25 supported species list.",
        )

    disc = None
    if current_user is not None:
        with db_session() as conn:
            row = conn.execute(
                """
                SELECT discovered_at, source FROM discoveries
                WHERE user_id = ? AND species_code = ?
                """,
                (current_user["id"], rec.species_code),
            ).fetchone()
            if row is not None:
                disc = (row["discovered_at"], row["source"])

    return SpeciesItem(
        **rec.to_dict(),
        discovered=disc is not None,
        discovered_at=disc[0] if disc else None,
        discovery_source=disc[1] if disc else None,
    )


@router.get("/{species_code}/image")
def get_species_image(species_code: str) -> FileResponse:
    """Serve the locally uploaded thumbnail image for a supported species."""
    if get_species(species_code) is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Species '{species_code}' is not in the 25 supported species list.",
        )
    img_path = find_species_image_path(species_code)
    if img_path is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"No thumbnail uploaded yet for '{species_code}'.",
        )
    return FileResponse(img_path)
