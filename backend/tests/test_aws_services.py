"""Mocked unit tests for AWS/LocalStack service abstractions (no LocalStack required)."""

from __future__ import annotations

import json
import sys
from pathlib import Path
from unittest.mock import MagicMock, patch

import pytest

BACKEND_ROOT = Path(__file__).resolve().parents[1]
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

from services.aws.config import AwsSettings  # noqa: E402
from services.database.base import DuplicateEntityError  # noqa: E402
from services.database.dynamo_repo import DynamoDBRepository  # noqa: E402
from services.database.geohash import encode_geohash, haversine_km  # noqa: E402
from services.database.sqlite_repo import SQLiteRepository  # noqa: E402
from services.inference import lambda_handler  # noqa: E402
from services.inference.queues import enqueue_inference_job, validate_job_message  # noqa: E402
from services.storage.base import validate_upload  # noqa: E402
from services.storage.local_storage import LocalStorageBackend  # noqa: E402
from services.storage.s3_storage import S3StorageBackend  # noqa: E402


def test_aws_settings_endpoint_overrides():
    cfg = AwsSettings(
        aws_mode="localstack",
        localstack_endpoint="http://localstack:4566",
        dynamodb_endpoint="http://ddb-custom:8000",
    )
    assert cfg.is_aws_enabled is True
    assert cfg.endpoint_for("dynamodb") == "http://ddb-custom:8000"
    assert cfg.endpoint_for("s3") == "http://localstack:4566"

    prod = AwsSettings(aws_mode="aws", localstack_endpoint="http://localhost:4566")
    assert prod.endpoint_for("s3") is None


def test_geohash_and_haversine():
    gh_pune = encode_geohash(18.5204, 73.8567, precision=5)
    assert len(gh_pune) == 5
    # Pune to Bhigwan is ~95-105 km
    dist = haversine_km(18.5204, 73.8567, 18.2905, 74.7632)
    assert 90.0 < dist < 110.0


def test_local_storage_roundtrip(tmp_path: Path):
    store = LocalStorageBackend(tmp_path)
    key = "uploads/images/test.jpg"
    store.put_bytes(key, b"abc123", "image/jpeg")
    assert store.exists(key) is True
    assert store.get_bytes(key) == b"abc123"
    assert store.generate_presigned_download(key) is None
    store.delete(key)
    assert store.exists(key) is False


def test_s3_storage_mocked_and_presigned():
    mock_client = MagicMock()
    mock_client.get_object.return_value = {"Body": MagicMock(read=lambda: b"photo-bytes")}
    mock_client.generate_presigned_url.return_value = "https://localstack/presigned"

    s3 = S3StorageBackend(bucket_name="birdsight-storage", kms_key_id="alias/test", client=mock_client)
    uri = s3.put_bytes("uploads/images/1.jpg", b"photo-bytes", "image/jpeg")
    assert uri == "s3://birdsight-storage/uploads/images/1.jpg"
    mock_client.put_object.assert_called_once()
    assert mock_client.put_object.call_args.kwargs["ServerSideEncryption"] == "aws:kms"

    assert s3.get_bytes("uploads/images/1.jpg") == b"photo-bytes"
    assert s3.generate_presigned_download("uploads/images/1.jpg") == "https://localstack/presigned"
    assert s3.generate_presigned_upload("uploads/images/2.jpg", "image/jpeg") == "https://localstack/presigned"


def test_validate_upload():
    assert validate_upload(b"123", "bird.jpg", "image") == ".jpg"
    with pytest.raises(ValueError):
        validate_upload(b"123", "doc.pdf", "image")
    with pytest.raises(ValueError):
        validate_upload(b"", "bird.wav", "audio")


def test_sqlite_repository_crud_and_jobs(tmp_path: Path):
    repo = SQLiteRepository(tmp_path / "repo.db")
    user = {
        "id": "u-1",
        "display_name": "Asha",
        "email": "asha@example.com",
        "password_hash": "hash",
        "created_at": "2026-12-20T00:00:00+00:00",
        "updated_at": "2026-12-20T00:00:00+00:00",
    }
    repo.create_user(user)
    with pytest.raises(DuplicateEntityError):
        repo.create_user({**user, "id": "u-2"})

    assert repo.add_discovery(
        {"user_id": "u-1", "species_code": "indian_roller", "source": "image", "discovered_at": "2026-12-20T01:00:00+00:00"}
    ) is True
    assert repo.add_discovery(
        {"user_id": "u-1", "species_code": "indian_roller", "source": "image", "discovered_at": "2026-12-20T02:00:00+00:00"}
    ) is False

    repo.create_inference_job(
        {
            "job_id": "j-1",
            "user_id": "u-1",
            "kind": "image",
            "status": "pending",
            "object_key": "uploads/images/j-1.jpg",
            "created_at": "2026-12-20T01:00:00+00:00",
            "updated_at": "2026-12-20T01:00:00+00:00",
        }
    )
    updated = repo.update_inference_job("j-1", status="completed", result={"status": "confident"})
    assert updated is not None
    assert updated["status"] == "completed"
    assert updated["result"]["status"] == "confident"


def test_dynamo_repository_sensitive_geohash_protection():
    mock_table = MagicMock()
    mock_resource = MagicMock()
    mock_resource.Table.return_value = mock_table
    repo = DynamoDBRepository(prefix="birdsight", resource=mock_resource)

    repo.create_sighting(
        {
            "id": "s-1",
            "user_id": "u-1",
            "species_code": "indian_bustard",
            "is_sensitive": True,
            "approx_latitude": 26.85,
            "approx_longitude": 70.75,
            "observed_at": "2026-12-20T00:00:00+00:00",
            "public_after": "2026-12-21T00:00:00+00:00",
        }
    )
    put_item = mock_table.put_item.call_args.kwargs["Item"]
    assert put_item["geohash_prefix"] == "PROTECTED"
    assert "approx_latitude" not in put_item
    assert "approx_longitude" not in put_item


def test_sqs_enqueue_and_validation():
    with pytest.raises(ValueError):
        validate_job_message({"job_id": "x"})

    mock_sqs = MagicMock()
    mock_sqs.get_queue_url.return_value = {"QueueUrl": "http://localstack:4566/0000/birdsight-image-inference"}
    mock_sqs.send_message.return_value = {"MessageId": "msg-1"}

    mid = enqueue_inference_job(
        job_id="job-1",
        kind="image",
        object_key="uploads/images/job-1.jpg",
        correlation_id="corr-1",
        sqs_client=mock_sqs,
    )
    assert mid == "msg-1"
    sent = json.loads(mock_sqs.send_message.call_args.kwargs["MessageBody"])
    assert sent["correlation_id"] == "corr-1"


def test_lambda_handler_dlq_and_failure_event():
    with patch("services.inference.lambda_handler.publish_alert") as mock_alert, \
         patch("services.inference.lambda_handler.emit_metric") as mock_metric:
        dlq_res = lambda_handler.handler({"Records": [{"body": '{"job_id":"j1"}'}]})
        assert dlq_res["processed_dlq_records"] == 1
        assert mock_alert.called
        assert mock_metric.called

        ev_res = lambda_handler.handler(
            {"detail-type": "InferenceFailed", "detail": {"job_id": "j2", "correlation_id": "c2"}}
        )
        assert ev_res["statusCode"] == 200
