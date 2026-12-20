"""Image and Audio bird identification routes wrapping the existing ml/ package."""

from __future__ import annotations

import logging
import tempfile
import uuid
from datetime import datetime, timezone
from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, Request, UploadFile, status

from app.badges import evaluate_and_award_badges
from app.database import db_session
from app.deps import get_optional_user
from app.ml_service import MLUnavailableError, run_audio_inference, run_image_inference
from app.schemas import (
    IdentifyAudioResponse,
    IdentifyImageResponse,
    PredictionCandidate,
)
from app.species_catalog import get_species_image_url
from services.aws.config import aws_settings
from services.database import get_repository
from services.inference.queues import enqueue_inference_job
from services.storage import get_storage_backend
from services.storage.base import build_upload_key

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1/identify", tags=["identify"])

_ALLOWED_IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}
_MAX_IMAGE_BYTES = 20 * 1024 * 1024

_ALLOWED_AUDIO_EXTS = {".wav", ".mp3", ".ogg", ".flac", ".m4a", ".aac", ".webm", ".3gp"}
_MAX_AUDIO_BYTES = 50 * 1024 * 1024
MAX_AUDIO_DURATION_SECONDS = 10.0


def _probe_audio_duration_s(audio_path: Path) -> float | None:
    """Best-effort audio duration probe using soundfile (falls back to wave)."""
    try:
        import soundfile as sf

        return float(sf.info(str(audio_path)).duration)
    except Exception:
        pass
    try:
        import wave

        with wave.open(str(audio_path), "rb") as wf:
            frames = wf.getnframes()
            rate = wf.getframerate()
            return frames / float(rate) if rate > 0 else None
    except Exception:
        return None


def _save_upload_to_temp(upload: UploadFile, max_bytes: int, suffix: str) -> Path:
    data = upload.file.read(max_bytes + 1)
    if not data:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is empty.",
        )
    if len(data) > max_bytes:
        limit_mb = max_bytes // (1024 * 1024)
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"Uploaded file exceeds the {limit_mb} MB limit.",
        )
    tmp = tempfile.NamedTemporaryFile(delete=False, suffix=suffix)
    try:
        tmp.write(data)
        tmp.flush()
    finally:
        tmp.close()
    return Path(tmp.name)


@router.post("/image", response_model=IdentifyImageResponse)
def identify_image_endpoint(
    file: UploadFile = File(...),
) -> IdentifyImageResponse:
    """Classify a bird photograph using BioCLIP 2 + LogisticRegression from ml/."""
    filename = file.filename or "upload.jpg"
    suffix = Path(filename).suffix.lower() or ".jpg"
    if suffix not in _ALLOWED_IMAGE_EXTS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported image format '{suffix}'. Allowed: {sorted(_ALLOWED_IMAGE_EXTS)}",
        )

    tmp_path = _save_upload_to_temp(file, _MAX_IMAGE_BYTES, suffix)
    try:
        raw = run_image_inference(tmp_path)
    except MLUnavailableError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc
    except Exception as exc:
        logger.exception("Image inference failed")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Image identification failed on the server.",
        ) from exc
    finally:
        tmp_path.unlink(missing_ok=True)

    # Only show species that exist in the 25-species Birddex.
    in_dex = [
        item
        for item in raw.get("top3", [])
        if item.get("in_collection", True) and item.get("species_code")
    ]
    top1_raw = raw.get("top1")
    if top1_raw and (not top1_raw.get("in_collection", True) or not top1_raw.get("species_code")):
        top1_raw = in_dex[0] if in_dex else None

    if top1_raw is None:
        return IdentifyImageResponse(
            source="image",
            top1=None,
            top3=[],
            confidence=0.0,
            status="no_detection",
            confidence_tier="not_sure",
            verified=False,
            sensitive=False,
            model_name=raw["model_name"],
            latency_ms=float(raw.get("latency_ms", 0.0)),
            message="No supported Birddex species matched this photo.",
        )

    top1 = PredictionCandidate(
        **top1_raw,
        image_url=get_species_image_url(top1_raw["species_code"]),
    )
    return IdentifyImageResponse(
        source="image",
        top1=top1,
        top3=[top1],
        confidence=float(top1.confidence),
        status=raw["status"],
        confidence_tier=raw.get("confidence_tier", "not_sure"),
        verified=False,
        sensitive=bool(top1.sensitive),
        model_name=raw["model_name"],
        latency_ms=float(raw.get("latency_ms", 0.0)),
        message=raw.get("message"),
    )


@router.post("/audio", response_model=IdentifyAudioResponse)
def identify_audio_endpoint(
    file: UploadFile = File(...),
    current_user: dict | None = Depends(get_optional_user),
) -> IdentifyAudioResponse:
    """Analyze a bird-call audio clip using BirdNET 3.0 from ml/.

    Returns multiple candidate cards so recordings with overlapping calls are
    presented honestly as separate possible detections.
    """
    filename = file.filename or "recording.wav"
    suffix = Path(filename).suffix.lower() or ".wav"
    if suffix not in _ALLOWED_AUDIO_EXTS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported audio format '{suffix}'. Allowed: {sorted(_ALLOWED_AUDIO_EXTS)}",
        )

    tmp_path = _save_upload_to_temp(file, _MAX_AUDIO_BYTES, suffix)
    duration_s = _probe_audio_duration_s(tmp_path)
    if duration_s is not None and duration_s > MAX_AUDIO_DURATION_SECONDS:
        tmp_path.unlink(missing_ok=True)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Audio clip is {duration_s:.1f}s long. "
                f"Please record up to {int(MAX_AUDIO_DURATION_SECONDS)} seconds."
            ),
        )
    try:
        raw = run_audio_inference(tmp_path)
    except MLUnavailableError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except (ValueError, RuntimeError) as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc
    except Exception as exc:
        logger.exception("Audio inference failed")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Audio identification failed on the server.",
        ) from exc
    finally:
        tmp_path.unlink(missing_ok=True)

    details = raw.get("details") or {}
    best_win = details.get("best_window")
    candidates: list[PredictionCandidate] = []
    for item in raw.get("top3", []):
        # Only show detections that belong to the 25-species Birddex.
        code = item.get("species_code")
        if not item.get("in_collection", False) or not code:
            continue
        candidates.append(
            PredictionCandidate(
                **item,
                time_window_s=best_win if len(candidates) == 0 and best_win else None,
                image_url=get_species_image_url(code),
            )
        )
    top1 = candidates[0] if candidates else None
    effective_status = raw["status"] if top1 is not None else "no_detection"
    effective_message = (
        raw.get("message")
        if top1 is not None
        else "No supported Birddex species detected in this recording."
    )

    newly_awarded: list[dict] = []
    if current_user is not None:
        now = datetime.now(timezone.utc).isoformat()
        with db_session() as conn:
            conn.execute(
                """
                INSERT INTO hear_sessions (user_id, status, candidate_count, created_at)
                VALUES (?, ?, ?, ?)
                """,
                (current_user["id"], raw["status"], len(candidates), now),
            )
            newly_awarded = evaluate_and_award_badges(conn, current_user["id"])

    return IdentifyAudioResponse(
        source="audio",
        candidates=candidates,
        top1=top1,
        confidence=float(top1.confidence) if top1 else 0.0,
        status=effective_status,
        confidence_tier=raw.get("confidence_tier", "not_sure") if top1 else "not_sure",
        verified=False,
        sensitive=any(c.sensitive for c in candidates),
        model_name=raw["model_name"],
        latency_ms=float(raw.get("latency_ms", 0.0)),
        message=effective_message,
        details=details,
        newly_awarded_badges=newly_awarded,
    )


def _enqueue_async_job(
    *,
    kind: str,
    file: UploadFile,
    request: Request,
    current_user: dict | None,
) -> dict:
    filename = file.filename or (f"upload.jpg" if kind == "image" else "recording.wav")
    suffix = Path(filename).suffix.lower() or (".jpg" if kind == "image" else ".wav")
    allowed = _ALLOWED_IMAGE_EXTS if kind == "image" else _ALLOWED_AUDIO_EXTS
    max_bytes = _MAX_IMAGE_BYTES if kind == "image" else _MAX_AUDIO_BYTES
    if suffix not in allowed:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported {kind} format '{suffix}'. Allowed: {sorted(allowed)}",
        )
    if not aws_settings.is_aws_enabled:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Async queue inference requires AWS_MODE=localstack or AWS_MODE=aws.",
        )

    data = file.file.read(max_bytes + 1)
    if not data or len(data) > max_bytes:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Uploaded {kind} file is empty or exceeds size limit.",
        )

    if kind == "audio":
        with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
            tmp.write(data)
            tmp_probe = Path(tmp.name)
        try:
            duration_s = _probe_audio_duration_s(tmp_probe)
        finally:
            tmp_probe.unlink(missing_ok=True)
        if duration_s is not None and duration_s > MAX_AUDIO_DURATION_SECONDS:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    f"Audio clip is {duration_s:.1f}s long. "
                    f"Please record up to {int(MAX_AUDIO_DURATION_SECONDS)} seconds."
                ),
            )

    job_id = str(uuid.uuid4())
    corr_id = getattr(request.state, "correlation_id", job_id)
    object_key = build_upload_key(kind, job_id, suffix)
    storage = get_storage_backend()
    storage.put_bytes(object_key, data, content_type=file.content_type or "application/octet-stream")

    now = datetime.now(timezone.utc).isoformat()
    repo = get_repository()
    job = repo.create_inference_job(
        {
            "job_id": job_id,
            "user_id": current_user["id"] if current_user else None,
            "kind": kind,
            "status": "pending",
            "object_key": object_key,
            "correlation_id": corr_id,
            "created_at": now,
            "updated_at": now,
        }
    )
    enqueue_inference_job(
        job_id=job_id,
        kind=kind,
        object_key=object_key,
        correlation_id=corr_id,
        user_id=current_user["id"] if current_user else None,
    )
    return {
        "job_id": job["job_id"],
        "kind": job["kind"],
        "status": job["status"],
        "correlation_id": corr_id,
    }


@router.post("/image/async", status_code=status.HTTP_202_ACCEPTED)
def identify_image_async(
    request: Request,
    file: UploadFile = File(...),
    current_user: dict | None = Depends(get_optional_user),
) -> dict:
    """Queue an asynchronous image identification job via S3 + SQS."""
    return _enqueue_async_job(kind="image", file=file, request=request, current_user=current_user)


@router.post("/audio/async", status_code=status.HTTP_202_ACCEPTED)
def identify_audio_async(
    request: Request,
    file: UploadFile = File(...),
    current_user: dict | None = Depends(get_optional_user),
) -> dict:
    """Queue an asynchronous audio identification job via S3 + SQS."""
    return _enqueue_async_job(kind="audio", file=file, request=request, current_user=current_user)


@router.get("/jobs/{job_id}")
def get_inference_job_status(job_id: str) -> dict:
    """Retrieve honest status and result of an asynchronous inference job."""
    repo = get_repository()
    job = repo.get_inference_job(job_id)
    if job is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Inference job not found.")
    return {
        "job_id": job["job_id"],
        "kind": job["kind"],
        "status": job["status"],
        "result": job.get("result"),
        "error": job.get("error"),
        "created_at": job["created_at"],
        "updated_at": job["updated_at"],
    }
