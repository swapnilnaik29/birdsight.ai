"""EventBridge application events and SNS operational alert publishers."""

from __future__ import annotations

import json
import logging
from typing import Any

from services.aws.clients import get_cached_client
from services.aws.config import aws_settings

logger = logging.getLogger("birdsight.aws.events")


def publish_event(detail_type: str, detail: dict[str, Any], *, source: str = "birdsight.backend") -> bool:
    """Publish an application domain event to EventBridge (no-op in ``local`` mode).

    Standard ``detail_type`` values:
    - ``NewSighting``
    - ``NewDiscovery``
    - ``InferenceCompleted``
    - ``InferenceFailed``
    """
    if not aws_settings.is_aws_enabled:
        return False
    try:
        client = get_cached_client("events")
        client.put_events(
            Entries=[
                {
                    "Source": source,
                    "DetailType": detail_type,
                    "Detail": json.dumps(detail, default=str),
                    "EventBusName": aws_settings.event_bus_name,
                }
            ]
        )
        return True
    except Exception as exc:
        logger.warning("EventBridge publish failed (%s): %s", detail_type, exc)
        return False


def publish_alert(subject: str, message: str, *, correlation_id: str | None = None) -> bool:
    """Send an operational alert to the SNS alerts topic (no-op in ``local`` mode)."""
    if not aws_settings.is_aws_enabled or not aws_settings.sns_alerts_topic_arn:
        return False
    try:
        client = get_cached_client("sns")
        payload = {"subject": subject, "message": message}
        if correlation_id:
            payload["correlation_id"] = correlation_id
        client.publish(
            TopicArn=aws_settings.sns_alerts_topic_arn,
            Subject=subject[:100],
            Message=json.dumps(payload),
        )
        return True
    except Exception as exc:
        logger.warning("SNS alert publish failed (%s): %s", subject, exc)
        return False
