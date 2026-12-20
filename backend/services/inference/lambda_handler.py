"""Lightweight AWS Lambda handler for event-driven automation and DLQ alerts.

Never runs BioCLIP 2 or BirdNET inference; handles EventBridge domain events,
SQS dead-letter queue alerts, and operational SNS notifications.
"""

from __future__ import annotations

import json
import logging
from typing import Any

from services.aws.events import publish_alert
from services.aws.telemetry import emit_metric

logger = logging.getLogger("birdsight.lambda")
logger.setLevel(logging.INFO)


def handler(event: dict[str, Any], _context: Any = None) -> dict[str, Any]:
    """Handle EventBridge events or SQS DLQ records."""
    if "Records" in event:
        # SQS DLQ notification batch
        count = 0
        for rec in event.get("Records", []):
            body = rec.get("body", "")
            publish_alert("BirdSight DLQ Message", f"Dead-lettered job received: {body[:500]}")
            emit_metric("DeadLetterMessages", 1)
            count += 1
        return {"statusCode": 200, "processed_dlq_records": count}

    detail_type = event.get("detail-type", "UnknownEvent")
    detail = event.get("detail", {})
    logger.info("Handled EventBridge event '%s': %s", detail_type, json.dumps(detail, default=str))
    emit_metric("ApplicationEvents", 1, dimensions={"DetailType": str(detail_type)})

    if detail_type == "InferenceFailed":
        publish_alert(
            "BirdSight Inference Failure",
            json.dumps(detail, default=str),
            correlation_id=detail.get("correlation_id"),
        )
    return {"statusCode": 200, "detail_type": detail_type}
