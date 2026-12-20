"""Persistent Audio Inference Worker (BirdNET 3.0 ONNX + ffmpeg).

Loads BirdNET 3.0 ONCE at worker startup, enforces the 10-second duration limit,
polls ``birdsight-audio-inference`` SQS queue, writes Birddex-filtered results
to DynamoDB/SQLite, and emits CloudWatch/EventBridge/SNS telemetry.
"""

from __future__ import annotations

import json
import logging
import signal
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

BACKEND_ROOT = Path(__file__).resolve().parents[2]
ML_SRC = BACKEND_ROOT.parent / "ml" / "src"
for p in (str(BACKEND_ROOT), str(ML_SRC)):
    if p not in sys.path:
        sys.path.insert(0, p)

from services.aws.config import aws_settings  # noqa: E402
from services.aws.events import publish_alert, publish_event  # noqa: E402
from services.aws.telemetry import configure_structured_logging, emit_metric  # noqa: E402
from services.database import get_repository  # noqa: E402
from services.inference.queues import (  # noqa: E402
    delete_message,
    receive_jobs,
    validate_job_message,
)
from services.storage import get_storage_backend  # noqa: E402

logger = logging.getLogger("birdsight.worker.audio")
MAX_AUDIO_SECONDS = 10.0
_RUNNING = True


def _handle_stop(_signum: int, _frame: Any) -> None:
    global _RUNNING
    logger.info("Shutdown signal received; stopping audio worker gracefully.")
    _RUNNING = False


def _filter_to_birddex(raw_result: dict[str, Any]) -> dict[str, Any]:
    candidates = [
        item for item in raw_result.get("top3", [])
        if item.get("in_collection", False) and item.get("species_code")
    ]
    raw_result["candidates"] = candidates
    raw_result["top1"] = candidates[0] if candidates else None
    raw_result["top3"] = candidates
    if not candidates:
        raw_result["status"] = "no_detection"
    return raw_result


def process_message(message: dict[str, Any], predictor: Any) -> None:
    repo = get_repository()
    storage = get_storage_backend()
    payload = validate_job_message(json.loads(message["Body"]))
    job_id = payload["job_id"]
    corr_id = payload.get("correlation_id", job_id)
    object_key = payload["object_key"]
    suffix = Path(object_key).suffix or ".wav"

    repo.update_inference_job(job_id, status="processing")
    start = time.perf_counter()

    with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
        tmp.write(storage.get_bytes(object_key))
        tmp_path = Path(tmp.name)

    try:
        from app.routers.identify import _probe_audio_duration_s

        dur = _probe_audio_duration_s(tmp_path)
        if dur is not None and dur > MAX_AUDIO_SECONDS:
            raise ValueError(f"Audio clip exceeds {int(MAX_AUDIO_SECONDS)}-second limit ({dur:.1f}s).")

        raw = predictor.predict(tmp_path).model_dump()
        filtered = _filter_to_birddex(raw)
        latency_ms = (time.perf_counter() - start) * 1000.0
        repo.update_inference_job(job_id, status="completed", result=filtered)
        emit_metric("AudioInferenceLatencyMs", latency_ms, unit="Milliseconds")
        publish_event(
            "InferenceCompleted",
            {"job_id": job_id, "kind": "audio", "correlation_id": corr_id, "status": filtered["status"]},
        )
        logger.info("Completed audio job %s in %.1f ms", job_id, latency_ms, extra={"correlation_id": corr_id})
    except Exception as exc:
        repo.update_inference_job(job_id, status="failed", error=str(exc))
        emit_metric("InferenceFailures", 1, dimensions={"Kind": "audio"})
        publish_event(
            "InferenceFailed",
            {"job_id": job_id, "kind": "audio", "correlation_id": corr_id, "error": str(exc)},
        )
        publish_alert("BirdSight Audio Worker Failure", f"Job {job_id} failed: {exc}", correlation_id=corr_id)
        raise
    finally:
        tmp_path.unlink(missing_ok=True)


def run_worker() -> None:
    configure_structured_logging()
    signal.signal(signal.SIGINT, _handle_stop)
    signal.signal(signal.SIGTERM, _handle_stop)

    if not aws_settings.is_aws_enabled:
        logger.warning("AWS_MODE=%s; audio worker requires localstack or aws mode to poll SQS.", aws_settings.aws_mode)
        return

    from birdsight_ml.audio import AudioPredictor

    logger.info("Preloading BirdNET 3.0 ONNX model once at worker startup...")
    predictor = AudioPredictor()
    predictor._ensure_loaded()
    logger.info("Audio worker ready and polling queue '%s'.", aws_settings.audio_queue_name)

    while _RUNNING:
        queue_url, messages = receive_jobs("audio", max_messages=1, wait_time_seconds=10)
        for msg in messages:
            try:
                process_message(msg, predictor)
                delete_message(queue_url, msg["ReceiptHandle"])
            except Exception as exc:
                logger.exception("Failed processing audio SQS message: %s", exc)


if __name__ == "__main__":
    run_worker()
