"""Repository protocol shared by SQLite (local) and DynamoDB (LocalStack/AWS)."""

from __future__ import annotations

from typing import Any, Protocol


class DuplicateEntityError(Exception):
    """Raised when a uniqueness constraint is violated (e.g. duplicate email)."""


class DataRepository(Protocol):
    # Users
    def create_user(self, user: dict[str, Any]) -> dict[str, Any]: ...
    def get_user_by_email(self, email: str) -> dict[str, Any] | None: ...
    def get_user_by_id(self, user_id: str) -> dict[str, Any] | None: ...

    # Discoveries (Birddex)
    def add_discovery(self, discovery: dict[str, Any]) -> bool: ...
    def list_discoveries(self, user_id: str) -> list[dict[str, Any]]: ...
    def delete_discovery(self, user_id: str, species_code: str) -> bool: ...

    # Sightings
    def create_sighting(self, sighting: dict[str, Any]) -> dict[str, Any]: ...
    def list_public_sightings(
        self,
        *,
        now_iso: str,
        species_code: str | None = None,
        limit: int = 150,
    ) -> list[dict[str, Any]]: ...
    def list_user_sightings(self, user_id: str, limit: int = 100) -> list[dict[str, Any]]: ...
    def query_sightings_near(
        self,
        *,
        latitude: float,
        longitude: float,
        radius_km: float,
        now_iso: str,
    ) -> list[dict[str, Any]]: ...

    # Hear sessions
    def record_hear_session(self, session: dict[str, Any]) -> None: ...
    def count_hear_sessions(self, user_id: str) -> int: ...

    # Badges
    def list_user_badges(self, user_id: str) -> list[dict[str, Any]]: ...
    def award_badge(self, user_id: str, badge_code: str, awarded_at: str) -> bool: ...

    # Async inference jobs
    def create_inference_job(self, job: dict[str, Any]) -> dict[str, Any]: ...
    def get_inference_job(self, job_id: str) -> dict[str, Any] | None: ...
    def update_inference_job(
        self,
        job_id: str,
        *,
        status: str,
        result: dict[str, Any] | None = None,
        error: str | None = None,
    ) -> dict[str, Any] | None: ...
