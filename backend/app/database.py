"""SQLite database connection, repeatable schema initialization, and helpers."""

from __future__ import annotations

import sqlite3
from collections.abc import Iterator
from contextlib import contextmanager
from pathlib import Path

from app.config import settings

SCHEMA_SQL = """
CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    display_name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE COLLATE NOCASE,
    password_hash TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);

CREATE TABLE IF NOT EXISTS discoveries (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id TEXT NOT NULL,
    species_code TEXT NOT NULL,
    source TEXT NOT NULL CHECK (source IN ('image', 'audio', 'manual')),
    confidence REAL,
    notes TEXT,
    discovered_at TEXT NOT NULL,
    UNIQUE (user_id, species_code),
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_discoveries_user ON discoveries(user_id);
CREATE INDEX IF NOT EXISTS idx_discoveries_species ON discoveries(species_code);

CREATE TABLE IF NOT EXISTS sightings (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    species_code TEXT NOT NULL,
    source TEXT NOT NULL CHECK (source IN ('image_ai', 'audio_ai', 'manual')),
    verification_status TEXT NOT NULL DEFAULT 'community_unverified'
        CHECK (verification_status IN ('ai_prediction', 'community_unverified', 'verified')),
    confidence REAL,
    observed_at TEXT NOT NULL,
    created_at TEXT NOT NULL,
    latitude REAL,
    longitude REAL,
    approx_latitude REAL,
    approx_longitude REAL,
    location_label TEXT NOT NULL,
    habitat_tag TEXT,
    notes TEXT,
    is_sensitive INTEGER NOT NULL DEFAULT 0,
    public_after TEXT NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_sightings_user ON sightings(user_id);
CREATE INDEX IF NOT EXISTS idx_sightings_species ON sightings(species_code);
CREATE INDEX IF NOT EXISTS idx_sightings_public_after ON sightings(public_after);

CREATE TABLE IF NOT EXISTS hear_sessions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id TEXT NOT NULL,
    status TEXT NOT NULL,
    candidate_count INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_hear_sessions_user ON hear_sessions(user_id);

CREATE TABLE IF NOT EXISTS badge_definitions (
    code TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    icon_key TEXT NOT NULL,
    category TEXT NOT NULL,
    threshold INTEGER NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS user_badges (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id TEXT NOT NULL,
    badge_code TEXT NOT NULL,
    awarded_at TEXT NOT NULL,
    UNIQUE (user_id, badge_code),
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (badge_code) REFERENCES badge_definitions(code) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_user_badges_user ON user_badges(user_id);
"""


def get_db_path(override: Path | None = None) -> Path:
    path = override if override is not None else settings.database_path
    path.parent.mkdir(parents=True, exist_ok=True)
    return path


def connect(db_path: Path | None = None) -> sqlite3.Connection:
    resolved = get_db_path(db_path)
    conn = sqlite3.connect(str(resolved), check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    conn.execute("PRAGMA journal_mode = WAL;")
    return conn


@contextmanager
def db_session(db_path: Path | None = None) -> Iterator[sqlite3.Connection]:
    conn = connect(db_path)
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def init_db(db_path: Path | None = None) -> None:
    """Create tables, indexes, badge definitions, and pan-India habitat seed idempotently."""
    from app.badges import seed_badge_definitions
    from app.seed_india import seed_india_sightings

    with db_session(db_path) as conn:
        conn.executescript(SCHEMA_SQL)
        seed_badge_definitions(conn)
        seed_india_sightings(conn)
