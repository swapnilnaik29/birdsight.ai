"""Centralized boto3 client factory without hardcoded endpoints or credentials."""

from __future__ import annotations

from functools import lru_cache
from typing import Any

from services.aws.config import AwsSettings, aws_settings


def build_boto_client(service_name: str, cfg: AwsSettings | None = None) -> Any:
    """Create a boto3 client respecting ``AWS_MODE`` and per-service endpoint overrides.

    Uses the standard AWS credential provider chain (environment variables,
    shared config, or EC2 IAM instance profile). Never hardcodes secrets.
    """
    import boto3
    from botocore.config import Config

    active = cfg or aws_settings
    endpoint_url = active.endpoint_for(service_name)
    kwargs: dict[str, Any] = {
        "region_name": active.region,
        "config": Config(retries={"max_attempts": 3, "mode": "standard"}),
    }
    if endpoint_url:
        kwargs["endpoint_url"] = endpoint_url
    return boto3.client(service_name, **kwargs)


def build_boto_resource(service_name: str, cfg: AwsSettings | None = None) -> Any:
    """Create a boto3 resource (e.g. DynamoDB) honoring endpoint overrides."""
    import boto3

    active = cfg or aws_settings
    endpoint_url = active.endpoint_for(service_name)
    kwargs: dict[str, Any] = {"region_name": active.region}
    if endpoint_url:
        kwargs["endpoint_url"] = endpoint_url
    return boto3.resource(service_name, **kwargs)


@lru_cache(maxsize=16)
def get_cached_client(service_name: str) -> Any:
    """Return a lazily cached boto3 client for the active configuration."""
    return build_boto_client(service_name, aws_settings)
