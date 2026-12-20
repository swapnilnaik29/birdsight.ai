"""Persistent Image Inference Worker (BioCLIP 2 + image_head.joblib).

Loads the model ONCE at worker startup, polls ``birdsight-image-inference`` SQS queue,
downloads uploaded images from S3, writes results to DynamoDB/SQLite, and publishes
CloudWatch metrics, EventBridge events, and SNS alerts on failures.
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
from services.storage.base import build_model_key  # noqa: E402

logger = logging.getLogger("birdsight.worker.image")
_RUNNING = True


def _handle_stop(_signum: int, _frame: Any) -> None:
    global _RUNNING
    logger.info("Shutdown signal received; stopping image worker gracefully.")
    _RUNNING = False


def _ensure_model_head_local() -> Path:
    """Download ``image_head.joblib`` from S3 in AWS mode, falling back to local ml/models/."""
    local_head = BACKEND_ROOT.parent / "ml" / "models" / "image_head.joblib"
    if aws_settings.is_aws_enabled:
        storage = get_storage_backend()
        model_key = build_model_key("image_head.joblib")
        try:
            if storage.exists(model_key):
                local_head.parent.mkdir(parents=True, exist_ok=True)
                local_head.write_bytes(storage.get_bytes(model_key))
                logger.info("Loaded image_head.joblib from S3 key '%s'", model_key)
        except Exception as exc:
            logger.warning("Falling back to local image_head.joblib (%s)", exc)
    return local_head


def _filter_to_birddex(raw_result: dict[str, Any]) -> dict[str, Any]:
    in_dex = [
        item for item in raw_result.get("top3", [])
        if item.get("in_collection", True) and item.get("species_code")
    ]
    top1 = raw_result.get("top1")
    if top1 and (not top1.get("in_collection", True) or not top1.get("species_code")):
        top1 = in_dex[0] if in_dex else None
    raw_result["top1"] = top1
    raw_result["top3"] = [top1] if top1 else []
    if top1 is None:
        raw_result["status"] = "no_detection"
    return raw_result


def process_message(message: dict[str, Any], predictor: Any) -> None:
    repo = get_repository()
    storage = get_storage_backend()
    payload = validate_job_message(json.loads(message["Body"]))
    job_id = payload["job_id"]
    corr_id = payload.get("correlation_id", job_id)
    object_key = payload["object_key"]
    suffix = Path(object_key).suffix or ".jpg"

    repo.update_inference_job(job_id, status="processing")
    start = time.perf_counter()

    with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
        tmp.write(storage.get_bytes(object_key))
        tmp_path = Path(tmp.name)

    try:
        raw = predictor.predict(tmp_path).model_dump()
        filtered = _filter_to_birddex(raw)
        latency_ms = (time.perf_counter() - start) * 1000.0
        repo.update_inference_job(job_id, status="completed", result=filtered)
        emit_metric("ImageInferenceLatencyMs", latency_ms, unit="Milliseconds")
        publish_event(
            "InferenceCompleted",
            {"job_id": job_id, "kind": "image", "correlation_id": corr_id, "status": filtered["status"]},
        )
        logger.info("Completed image job %s in %.1f ms", job_id, latency_ms, extra={"correlation_id": corr_id})
    except Exception as exc:
        repo.update_inference_job(job_id, status="failed", error=str(exc))
        emit_metric("InferenceFailures", 1, dimensions={"Kind": "image"})
        publish_event(
            "InferenceFailed",
            {"job_id": job_id, "kind": "image", "correlation_id": corr_id, "error": str(exc)},
        )
        publish_alert("BirdSight Image Worker Failure", f"Job {job_id} failed: {exc}", correlation_id=corr_id)
        raise
    finally:
        tmp_path.unlink(missing_ok=True)


def run_worker() -> None:
    configure_structured_logging()
    signal.signal(signal.SIGINT, _handle_stop)
    signal.signal(signal.SIGTERM, _handle_stop)

    if not aws_settings.is_aws_enabled:
        logger.warning("AWS_MODE=%s; image worker requires localstack or aws mode to poll SQS.", aws_settings.aws_mode)
        return

    _ensure_model_head_local()
    from birdsight_ml.image import ImagePredictor

    logger.info("Preloading BioCLIP 2 + LogisticRegression head once at worker startup...")
    predictor = ImagePredictor()
    predictor._ensure_loaded()
    logger.info("Image worker ready and polling queue '%s'.", aws_settings.image_queue_name)

    while _RUNNING:
        queue_url, messages = receive_jobs("image", max_messages=1, wait_time_seconds=10)
        for msg in messages:
            try:
                process_message(msg, predictor)
                delete_message(queue_url, msg["ReceiptHandle"])
            except Exception as exc:
                logger.exception("Failed processing image SQS message: %s", exc)


if __name__ == "__main__":
    run_worker()
