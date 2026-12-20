"""birdsight.ai FastAPI application entrypoint."""

from __future__ import annotations

import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.database import init_db
from app.ml_service import get_ml_status
from app.routers import auth, birddex, identify, profile, sightings, species
from app.species_catalog import load_species_catalog

logging.basicConfig(
    level=logging.DEBUG if settings.debug else logging.INFO,
    format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
)
logger = logging.getLogger("birdsight.api")


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    catalog = load_species_catalog()
    ml = get_ml_status()
    logger.info(
        "birdsight.ai API started (species=%d, image_ready=%s, audio_ready=%s)",
        len(catalog),
        ml["image"]["ready"],
        ml["audio"]["ready"],
    )
    yield


app = FastAPI(
    title="birdsight.ai Local API",
    description="Local LAN backend for birdsight.ai — Birddex, visual & audio identification, and privacy-safe sightings.",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(species.router)
app.include_router(birddex.router)
app.include_router(identify.router)
app.include_router(sightings.router)
app.include_router(profile.router)


@app.get("/health", tags=["health"])
@app.get("/api/v1/health", tags=["health"])
def health_check() -> dict:
    """Return service health, species count, and honest ML readiness status."""
    catalog = load_species_catalog()
    return {
        "status": "ok",
        "service": "birdsight.ai",
        "version": "1.0.0",
        "species_count": len(catalog),
        "ml": get_ml_status(),
    }
