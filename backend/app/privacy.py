"""Privacy safeguards for community sightings and sensitive species."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone

from app.config import settings


def round_coordinate(value: float | None, precision: float | None = None) -> float | None:
    """Round a latitude/longitude to a coarse grid cell so exact spots are not exposed."""
    if value is None:
        return None
    step = precision if precision is not None else settings.public_coord_precision
    if step <= 0:
        step = 0.05
    rounded = round(round(value / step) * step, 4)
    return rounded


def sanitize_sighting_location(
    *,
    latitude: float | None,
    longitude: float | None,
    location_label: str,
    is_sensitive: bool,
    observed_at_iso: str,
) -> dict:
    """Compute safe public coordinates, label, and visibility delay for a sighting.

    For sensitive species:
    - Public coordinates are suppressed (set to None).
    - Public location label is generalized to protect exact nesting/roosting sites.
    - Public visibility is delayed by ``sensitive_delay_hours``.
    """
    now = datetime.now(timezone.utc)
    if is_sensitive:
        public_after = (now + timedelta(hours=settings.sensitive_delay_hours)).isoformat()
        return {
            "approx_latitude": None,
            "approx_longitude": None,
            "public_label": "Region protected (sensitive species)",
            "public_after": public_after,
            "location_suppressed": True,
        }

    # For non-sensitive species, keep the exact submitted coordinates.
    return {
        "approx_latitude": latitude,
        "approx_longitude": longitude,
        "public_label": location_label.strip(),
        "public_after": now.isoformat(),
        "location_suppressed": False,
    }


def is_sighting_delayed(public_after_iso: str) -> bool:
    """Return True if a sighting is still within its sensitive-species delay window."""
    try:
        dt = datetime.fromisoformat(public_after_iso)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt > datetime.now(timezone.utc)
    except ValueError:
        return False
