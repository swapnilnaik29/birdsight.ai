"""SQS publishing, consumption, and validation for asynchronous ML inference."""

from __future__ import annotations

import json
import logging
from typing import Any

from services.aws.clients import get_cached_client
from services.aws.config import aws_settings

logger = logging.getLogger("birdsight.inference.queues")


def _queue_name_for_kind(kind: str) -> str:
    if kind == "image":
        return aws_settings.image_queue_name
    if kind == "audio":
        return aws_settings.audio_queue_name
    raise ValueError(f"Unsupported inference kind: {kind}")


def validate_job_message(payload: dict[str, Any]) -> dict[str, Any]:
    required = ("job_id", "kind", "object_key")
    missing = [k for k in required if not payload.get(k)]
    if missing:
        raise ValueError(f"Inference queue message missing fields: {missing}")
    if payload["kind"] not in {"image", "audio"}:
        raise ValueError(f"Invalid job kind: {payload['kind']}")
    return payload


def resolve_queue_url(queue_name: str, sqs_client: Any | None = None) -> str:
    client = sqs_client or get_cached_client("sqs")
    return str(client.get_queue_url(QueueName=queue_name)["QueueUrl"])


def enqueue_inference_job(
    *,
    job_id: str,
    kind: str,
    object_key: str,
    correlation_id: str,
    user_id: str | None = None,
    sqs_client: Any | None = None,
) -> str:
    """Publish a validated inference job message to the appropriate SQS queue."""
    payload = validate_job_message(
        {
            "job_id": job_id,
            "kind": kind,
            "object_key": object_key,
            "correlation_id": correlation_id,
            "user_id": user_id,
        }
    )
    client = sqs_client or get_cached_client("sqs")
    queue_url = resolve_queue_url(_queue_name_for_kind(kind), client)
    resp = client.send_message(
        QueueUrl=queue_url,
        MessageBody=json.dumps(payload),
        MessageAttributes={
            "CorrelationId": {"DataType": "String", "StringValue": correlation_id},
            "JobKind": {"DataType": "String", "StringValue": kind},
        },
    )
    return str(resp["MessageId"])


def receive_jobs(
    kind: str,
    *,
    max_messages: int = 1,
    wait_time_seconds: int = 10,
    sqs_client: Any | None = None,
) -> tuple[str, list[dict[str, Any]]]:
    client = sqs_client or get_cached_client("sqs")
    queue_url = resolve_queue_url(_queue_name_for_kind(kind), client)
    resp = client.receive_message(
        QueueUrl=queue_url,
        MaxNumberOfMessages=max_messages,
        WaitTimeSeconds=wait_time_seconds,
        VisibilityTimeout=aws_settings.sqs_visibility_timeout,
        MessageAttributeNames=["All"],
    )
    return queue_url, list(resp.get("Messages", []))


def delete_message(queue_url: str, receipt_handle: str, sqs_client: Any | None = None) -> None:
    client = sqs_client or get_cached_client("sqs")
    client.delete_message(QueueUrl=queue_url, ReceiptHandle=receipt_handle)
