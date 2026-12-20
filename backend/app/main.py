"""birdsight.ai FastAPI application entrypoint."""

from __future__ import annotations

import logging
import uuid
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.database import init_db
from app.ml_service import get_ml_status
from app.routers import auth, birddex, identify, profile, sightings, species
from app.species_catalog import load_species_catalog
from services.aws.config import aws_settings
from services.aws.telemetry import configure_structured_logging, emit_metric

configure_structured_logging(debug=settings.debug)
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


@app.middleware("http")
async def correlation_and_metrics_middleware(request: Request, call_next):
    corr_id = request.headers.get("X-Correlation-ID") or str(uuid.uuid4())
    request.state.correlation_id = corr_id
    response = await call_next(request)
    response.headers["X-Correlation-ID"] = corr_id
    emit_metric("ApiRequests", 1, dimensions={"Method": request.method})
    if response.status_code >= 500:
        emit_metric("ApiErrors", 1, dimensions={"Status": str(response.status_code)})
    return response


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
        "aws_mode": aws_settings.aws_mode,
        "species_count": len(catalog),
        "ml": get_ml_status(),
    }
