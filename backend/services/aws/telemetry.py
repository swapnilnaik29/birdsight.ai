"""Structured JSON logging and CloudWatch metrics emitter."""

from __future__ import annotations

import json
import logging
from datetime import datetime, timezone
from typing import Any

from services.aws.clients import get_cached_client
from services.aws.config import aws_settings

logger = logging.getLogger("birdsight.telemetry")


class JsonFormatter(logging.Formatter):
    """Structured JSON formatter including timestamp, severity, and correlation_id."""

    def format(self, record: logging.LogRecord) -> str:
        payload: dict[str, Any] = {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "message": record.getMessage(),
        }
        correlation_id = getattr(record, "correlation_id", None)
        if correlation_id:
            payload["correlation_id"] = correlation_id
        if record.exc_info:
            payload["exception"] = self.formatException(record.exc_info)
        return json.dumps(payload, default=str)


def configure_structured_logging(*, debug: bool = False) -> None:
    """Attach structured JSON formatting to the root logger when running in AWS/container mode."""
    root = logging.getLogger()
    root.setLevel(logging.DEBUG if debug else logging.INFO)
    if aws_settings.is_aws_enabled:
        handler = logging.StreamHandler()
        handler.setFormatter(JsonFormatter())
        root.handlers = [handler]


def emit_metric(
    metric_name: str,
    value: float,
    *,
    unit: str = "Count",
    dimensions: dict[str, str] | None = None,
) -> None:
    """Publish a custom metric to CloudWatch (no-op in ``local`` mode)."""
    if not aws_settings.is_aws_enabled:
        return
    try:
        client = get_cached_client("cloudwatch")
        metric_datum: dict[str, Any] = {
            "MetricName": metric_name,
            "Value": float(value),
            "Unit": unit,
            "Timestamp": datetime.now(timezone.utc),
        }
        if dimensions:
            metric_datum["Dimensions"] = [
                {"Name": k, "Value": v} for k, v in dimensions.items()
            ]
        client.put_metric_data(
            Namespace=aws_settings.cloudwatch_namespace,
            MetricData=[metric_datum],
        )
    except Exception as exc:
        logger.debug("CloudWatch PutMetricData skipped (%s): %s", metric_name, exc)
