"""LocalStack integration tests (skipped unless RUN_LOCALSTACK_TESTS=1)."""

from __future__ import annotations

import os
import sys
import uuid
from pathlib import Path

import pytest

BACKEND_ROOT = Path(__file__).resolve().parents[1]
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

pytestmark = pytest.mark.skipif(
    os.getenv("RUN_LOCALSTACK_TESTS") != "1",
    reason="Set RUN_LOCALSTACK_TESTS=1 with LocalStack running to execute integration tests.",
)


def test_localstack_s3_and_sqs_roundtrip():
    from services.inference.queues import enqueue_inference_job, receive_jobs, delete_message
    from services.storage.s3_storage import S3StorageBackend

    s3 = S3StorageBackend()
    key = f"uploads/images/integration-{uuid.uuid4()}.jpg"
    s3.put_bytes(key, b"fake-jpeg", "image/jpeg")
    assert s3.exists(key) is True
    assert s3.get_bytes(key) == b"fake-jpeg"
    s3.delete(key)

    job_id = str(uuid.uuid4())
    enqueue_inference_job(job_id=job_id, kind="image", object_key=key, correlation_id=job_id)
    q_url, messages = receive_jobs("image", max_messages=1, wait_time_seconds=2)
    assert len(messages) >= 1
    delete_message(q_url, messages[0]["ReceiptHandle"])
