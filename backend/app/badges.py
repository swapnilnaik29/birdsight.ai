"""Single source of truth for birdsight.ai badge definitions and award rules."""

from __future__ import annotations

import sqlite3
from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Any


@dataclass(frozen=True)
class BadgeRule:
    code: str
    title: str
    description: str
    icon_key: str
    category: str
    threshold: int
    sort_order: int


BADGE_RULES: tuple[BadgeRule, ...] = (
    BadgeRule(
        code="first_discovery",
        title="First Discovery",
        description="Log your very first bird species in your personal Birddex.",
        icon_key="feather",
        category="collection",
        threshold=1,
        sort_order=1,
    ),
    BadgeRule(
        code="feather_collector",
        title="Feather Collector",
        description="Discover 5 different species from the 25-species winter guide.",
        icon_key="wing",
        category="collection",
        threshold=5,
        sort_order=2,
    ),
    BadgeRule(
        code="wetland_wanderer",
        title="Wetland Wanderer",
        description="Discover 10 supported species in your Birddex.",
        icon_key="water",
        category="collection",
        threshold=10,
        sort_order=3,
    ),
    BadgeRule(
        code="dawn_listener",
        title="Dawn Listener",
        description="Complete 3 listening sessions with Hear Mode.",
        icon_key="sound_wave",
        category="listening",
        threshold=3,
        sort_order=4,
    ),
    BadgeRule(
        code="field_observer",
        title="Field Observer",
        description="Share 3 responsible community sightings.",
        icon_key="binoculars",
        category="community",
        threshold=3,
        sort_order=5,
    ),
    BadgeRule(
        code="quiet_steward",
        title="Quiet Steward",
        description="Record discoveries across 3 distinct habitat notes without disturbing wildlife.",
        icon_key="leaf",
        category="community",
        threshold=3,
        sort_order=6,
    ),
    BadgeRule(
        code="complete_field_guide",
        title="Complete Field Guide",
        description="Discover all 25 supported bird species in your Birddex.",
        icon_key="compass",
        category="collection",
        threshold=25,
        sort_order=7,
    ),
)


def seed_badge_definitions(conn: sqlite3.Connection) -> None:
    """Insert or update badge definitions idempotently."""
    for rule in BADGE_RULES:
        conn.execute(
            """
            INSERT INTO badge_definitions (code, title, description, icon_key, category, threshold, sort_order)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(code) DO UPDATE SET
                title = excluded.title,
                description = excluded.description,
                icon_key = excluded.icon_key,
                category = excluded.category,
                threshold = excluded.threshold,
                sort_order = excluded.sort_order
            """,
            (
                rule.code,
                rule.title,
                rule.description,
                rule.icon_key,
                rule.category,
                rule.threshold,
                rule.sort_order,
            ),
        )


def compute_user_metrics(conn: sqlite3.Connection, user_id: str) -> dict[str, int]:
    """Compute current legitimate activity counts for a user."""
    discovered_count = conn.execute(
        "SELECT COUNT(*) FROM discoveries WHERE user_id = ?", (user_id,)
    ).fetchone()[0]
    sightings_count = conn.execute(
        "SELECT COUNT(*) FROM sightings WHERE user_id = ?", (user_id,)
    ).fetchone()[0]
    hear_count = conn.execute(
        "SELECT COUNT(*) FROM hear_sessions WHERE user_id = ?", (user_id,)
    ).fetchone()[0]
    distinct_habitats = conn.execute(
        """
        SELECT COUNT(DISTINCT LOWER(TRIM(habitat_tag)))
        FROM sightings
        WHERE user_id = ? AND habitat_tag IS NOT NULL AND TRIM(habitat_tag) != ''
        """,
        (user_id,),
    ).fetchone()[0]

    return {
        "first_discovery": int(discovered_count),
        "feather_collector": int(discovered_count),
        "wetland_wanderer": int(discovered_count),
        "dawn_listener": int(hear_count),
        "field_observer": int(sightings_count),
        "quiet_steward": int(distinct_habitats),
        "complete_field_guide": int(discovered_count),
    }


def evaluate_and_award_badges(
    conn: sqlite3.Connection, user_id: str
) -> list[dict[str, Any]]:
    """Award any newly eligible badges for a user while preventing duplicates."""
    metrics = compute_user_metrics(conn, user_id)
    now = datetime.now(timezone.utc).isoformat()
    existing = {
        row["badge_code"]
        for row in conn.execute(
            "SELECT badge_code FROM user_badges WHERE user_id = ?", (user_id,)
        ).fetchall()
    }

    newly_awarded: list[dict[str, Any]] = []
    for rule in BADGE_RULES:
        if rule.code in existing:
            continue
        current = metrics.get(rule.code, 0)
        if current >= rule.threshold:
            cursor = conn.execute(
                """
                INSERT OR IGNORE INTO user_badges (user_id, badge_code, awarded_at)
                VALUES (?, ?, ?)
                """,
                (user_id, rule.code, now),
            )
            if cursor.rowcount > 0:
                newly_awarded.append(
                    {
                        "code": rule.code,
                        "title": rule.title,
                        "description": rule.description,
                        "icon_key": rule.icon_key,
                        "awarded_at": now,
                    }
                )
    return newly_awarded


def get_user_badges(conn: sqlite3.Connection, user_id: str) -> list[dict[str, Any]]:
    """Return all badge definitions paired with the user's progress and earned state."""
    metrics = compute_user_metrics(conn, user_id)
    earned_rows = {
        row["badge_code"]: row["awarded_at"]
        for row in conn.execute(
            "SELECT badge_code, awarded_at FROM user_badges WHERE user_id = ?", (user_id,)
        ).fetchall()
    }

    result: list[dict[str, Any]] = []
    for rule in BADGE_RULES:
        awarded_at = earned_rows.get(rule.code)
        result.append(
            {
                "code": rule.code,
                "title": rule.title,
                "description": rule.description,
                "icon_key": rule.icon_key,
                "category": rule.category,
                "threshold": rule.threshold,
                "current_value": min(metrics.get(rule.code, 0), rule.threshold),
                "earned": awarded_at is not None,
                "awarded_at": awarded_at,
            }
        )
    return result
