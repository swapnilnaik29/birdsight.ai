"""Application configuration loaded from environment variables."""

from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]


def _load_dotenv(env_path: Path) -> None:
    """Minimal .env loader (does not override already-set environment variables)."""
    if not env_path.is_file():
        return
    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        if key and key not in os.environ:
            os.environ[key] = value


_load_dotenv(REPO_ROOT / "backend" / ".env")


@dataclass(frozen=True)
class Settings:
    host: str = field(default_factory=lambda: os.getenv("BIRDSIGHT_HOST", "0.0.0.0"))
    port: int = field(default_factory=lambda: int(os.getenv("BIRDSIGHT_PORT", "8000")))
    debug: bool = field(
        default_factory=lambda: os.getenv("BIRDSIGHT_DEBUG", "false").lower() == "true"
    )
    database_path: Path = field(
        default_factory=lambda: Path(
            os.getenv("BIRDSIGHT_DATABASE_PATH", str(REPO_ROOT / "backend" / "data" / "birdsight.db"))
        )
    )
    secret_key: str = field(
        default_factory=lambda: os.getenv(
            "BIRDSIGHT_SECRET_KEY", "birdsight-local-dev-secret-change-in-env"
        )
    )
    token_expire_minutes: int = field(
        default_factory=lambda: int(os.getenv("BIRDSIGHT_TOKEN_EXPIRE_MINUTES", "10080"))
    )
    cors_origins_raw: str = field(default_factory=lambda: os.getenv("BIRDSIGHT_CORS_ORIGINS", "*"))
    ml_dir: Path = field(
        default_factory=lambda: Path(os.getenv("BIRDSIGHT_ML_DIR", str(REPO_ROOT / "ml")))
    )
    public_coord_precision: float = field(
        default_factory=lambda: float(os.getenv("BIRDSIGHT_PUBLIC_COORD_PRECISION", "0.05"))
    )
    sensitive_delay_hours: int = field(
        default_factory=lambda: int(os.getenv("BIRDSIGHT_SENSITIVE_DELAY_HOURS", "24"))
    )

    @property
    def cors_origins(self) -> list[str]:
        raw = self.cors_origins_raw.strip()
        if not raw or raw == "*":
            return ["*"]
        return [origin.strip() for origin in raw.split(",") if origin.strip()]

    @property
    def species_yaml_path(self) -> Path:
        return self.ml_dir / "configs" / "species.yaml"

    @property
    def audio_map_yaml_path(self) -> Path:
        return self.ml_dir / "configs" / "audio_species_map.yaml"

    @property
    def image_head_path(self) -> Path:
        return self.ml_dir / "models" / "image_head.joblib"


settings = Settings()
