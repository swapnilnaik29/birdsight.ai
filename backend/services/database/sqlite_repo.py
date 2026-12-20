"""SQLite DataRepository implementation preserving all existing local tables."""

from __future__ import annotations

import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from app.database import db_session, init_db
from services.database.base import DuplicateEntityError
from services.database.geohash import haversine_km

_JOBS_SCHEMA_SQL = """
CREATE TABLE IF NOT EXISTS inference_jobs (
    job_id TEXT PRIMARY KEY,
    user_id TEXT,
    kind TEXT NOT NULL CHECK (kind IN ('image', 'audio')),
    status TEXT NOT NULL CHECK (status IN ('pending', 'processing', 'completed', 'failed')),
    object_key TEXT NOT NULL,
    correlation_id TEXT,
    result_json TEXT,
    error TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_inference_jobs_status ON inference_jobs(status);
"""


class SQLiteRepository:
    def __init__(self, db_path: Path | None = None) -> None:
        self.db_path = db_path
        init_db(db_path)
        with db_session(db_path) as conn:
            conn.executescript(_JOBS_SCHEMA_SQL)

    def create_user(self, user: dict[str, Any]) -> dict[str, Any]:
        try:
            with db_session(self.db_path) as conn:
                conn.execute(
                    """
                    INSERT INTO users (id, display_name, email, password_hash, created_at, updated_at)
                    VALUES (?, ?, ?, ?, ?, ?)
                    """,
                    (
                        user["id"],
                        user["display_name"],
                        user["email"].strip().lower(),
                        user["password_hash"],
                        user["created_at"],
                        user["updated_at"],
                    ),
                )
        except sqlite3.IntegrityError as exc:
            raise DuplicateEntityError("An account with this email already exists.") from exc
        return user

    def get_user_by_email(self, email: str) -> dict[str, Any] | None:
        with db_session(self.db_path) as conn:
            row = conn.execute(
                "SELECT * FROM users WHERE email = ?", (email.strip().lower(),)
            ).fetchone()
        return dict(row) if row else None

    def get_user_by_id(self, user_id: str) -> dict[str, Any] | None:
        with db_session(self.db_path) as conn:
            row = conn.execute("SELECT * FROM users WHERE id = ?", (user_id,)).fetchone()
        return dict(row) if row else None

    def add_discovery(self, discovery: dict[str, Any]) -> bool:
        with db_session(self.db_path) as conn:
            cur = conn.execute(
                """
                INSERT OR IGNORE INTO discoveries (user_id, species_code, source, confidence, notes, discovered_at)
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                (
                    discovery["user_id"],
                    discovery["species_code"],
                    discovery["source"],
                    discovery.get("confidence"),
                    discovery.get("notes"),
                    discovery["discovered_at"],
                ),
            )
            return cur.rowcount > 0

    def list_discoveries(self, user_id: str) -> list[dict[str, Any]]:
        with db_session(self.db_path) as conn:
            rows = conn.execute(
                "SELECT * FROM discoveries WHERE user_id = ? ORDER BY discovered_at DESC",
                (user_id,),
            ).fetchall()
        return [dict(r) for r in rows]

    def delete_discovery(self, user_id: str, species_code: str) -> bool:
        with db_session(self.db_path) as conn:
            cur = conn.execute(
                "DELETE FROM discoveries WHERE user_id = ? AND species_code = ?",
                (user_id, species_code),
            )
            return cur.rowcount > 0

    def create_sighting(self, sighting: dict[str, Any]) -> dict[str, Any]:
        with db_session(self.db_path) as conn:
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
                    sighting["id"],
                    sighting["user_id"],
                    sighting["species_code"],
                    sighting["source"],
                    sighting["verification_status"],
                    sighting.get("confidence"),
                    sighting["observed_at"],
                    sighting["created_at"],
                    sighting.get("latitude"),
                    sighting.get("longitude"),
                    sighting.get("approx_latitude"),
                    sighting.get("approx_longitude"),
                    sighting["location_label"],
                    sighting.get("habitat_tag"),
                    sighting.get("notes"),
                    1 if sighting.get("is_sensitive") else 0,
                    sighting["public_after"],
                ),
            )
        return sighting

    def list_public_sightings(
        self,
        *,
        now_iso: str,
        species_code: str | None = None,
        limit: int = 150,
    ) -> list[dict[str, Any]]:
        with db_session(self.db_path) as conn:
            if species_code:
                rows = conn.execute(
                    """
                    SELECT * FROM sightings
                    WHERE species_code = ? AND public_after <= ?
                    ORDER BY observed_at DESC LIMIT ?
                    """,
                    (species_code, now_iso, limit),
                ).fetchall()
            else:
                rows = conn.execute(
                    """
                    SELECT * FROM sightings
                    WHERE public_after <= ?
                    ORDER BY observed_at DESC LIMIT ?
                    """,
                    (now_iso, limit),
                ).fetchall()
        return [dict(r) for r in rows]

    def list_user_sightings(self, user_id: str, limit: int = 100) -> list[dict[str, Any]]:
        with db_session(self.db_path) as conn:
            rows = conn.execute(
                "SELECT * FROM sightings WHERE user_id = ? ORDER BY observed_at DESC LIMIT ?",
                (user_id, limit),
            ).fetchall()
        return [dict(r) for r in rows]

    def query_sightings_near(
        self,
        *,
        latitude: float,
        longitude: float,
        radius_km: float,
        now_iso: str,
    ) -> list[dict[str, Any]]:
        items = self.list_public_sightings(now_iso=now_iso, limit=300)
        nearby: list[dict[str, Any]] = []
        for s in items:
            if s.get("is_sensitive") or s.get("approx_latitude") is None or s.get("approx_longitude") is None:
                continue
            dist = haversine_km(latitude, longitude, float(s["approx_latitude"]), float(s["approx_longitude"]))
            if dist <= radius_km:
                item = dict(s)
                item["distance_km"] = round(dist, 2)
                nearby.append(item)
        nearby.sort(key=lambda x: x["distance_km"])
        return nearby

    def record_hear_session(self, session: dict[str, Any]) -> None:
        with db_session(self.db_path) as conn:
            conn.execute(
                """
                INSERT INTO hear_sessions (user_id, status, candidate_count, created_at)
                VALUES (?, ?, ?, ?)
                """,
                (
                    session["user_id"],
                    session["status"],
                    int(session.get("candidate_count", 0)),
                    session["created_at"],
                ),
            )

    def count_hear_sessions(self, user_id: str) -> int:
        with db_session(self.db_path) as conn:
            return int(
                conn.execute("SELECT COUNT(*) FROM hear_sessions WHERE user_id = ?", (user_id,)).fetchone()[0]
            )

    def list_user_badges(self, user_id: str) -> list[dict[str, Any]]:
        with db_session(self.db_path) as conn:
            rows = conn.execute(
                "SELECT badge_code, awarded_at FROM user_badges WHERE user_id = ?",
                (user_id,),
            ).fetchall()
        return [dict(r) for r in rows]

    def award_badge(self, user_id: str, badge_code: str, awarded_at: str) -> bool:
        with db_session(self.db_path) as conn:
            cur = conn.execute(
                "INSERT OR IGNORE INTO user_badges (user_id, badge_code, awarded_at) VALUES (?, ?, ?)",
                (user_id, badge_code, awarded_at),
            )
            return cur.rowcount > 0

    def create_inference_job(self, job: dict[str, Any]) -> dict[str, Any]:
        with db_session(self.db_path) as conn:
            conn.execute(
                """
                INSERT INTO inference_jobs (
                    job_id, user_id, kind, status, object_key, correlation_id,
                    result_json, error, created_at, updated_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    job["job_id"],
                    job.get("user_id"),
                    job["kind"],
                    job["status"],
                    job["object_key"],
                    job.get("correlation_id"),
                    json.dumps(job["result"]) if job.get("result") is not None else None,
                    job.get("error"),
                    job["created_at"],
                    job["updated_at"],
                ),
            )
        return job

    def get_inference_job(self, job_id: str) -> dict[str, Any] | None:
        with db_session(self.db_path) as conn:
            row = conn.execute("SELECT * FROM inference_jobs WHERE job_id = ?", (job_id,)).fetchone()
        if row is None:
            return None
        d = dict(row)
        d["result"] = json.loads(d["result_json"]) if d.get("result_json") else None
        return d

    def update_inference_job(
        self,
        job_id: str,
        *,
        status: str,
        result: dict[str, Any] | None = None,
        error: str | None = None,
    ) -> dict[str, Any] | None:
        now = datetime.now(timezone.utc).isoformat()
        with db_session(self.db_path) as conn:
            conn.execute(
                """
                UPDATE inference_jobs
                SET status = ?, result_json = ?, error = ?, updated_at = ?
                WHERE job_id = ?
                """,
                (
                    status,
                    json.dumps(result) if result is not None else None,
                    error,
                    now,
                    job_id,
                ),
            )
        return self.get_inference_job(job_id)
