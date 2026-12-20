"""Secrets Manager and SSM Parameter Store helpers with safe local fallback."""

from __future__ import annotations

import json
import logging
import os
from functools import lru_cache

from services.aws.clients import get_cached_client
from services.aws.config import aws_settings

logger = logging.getLogger("birdsight.aws.secrets")


@lru_cache(maxsize=8)
def get_jwt_secret(fallback: str = "birdsight-local-dev-secret-change-in-env") -> str:
    """Retrieve the HS256 JWT signing secret.

    - In ``local`` mode: reads ``JWT_SECRET`` / ``BIRDSIGHT_SECRET_KEY`` env vars.
    - In ``localstack`` / ``aws`` mode: reads from Secrets Manager first,
      falling back to environment variables only if explicitly allowed/configured.
    """
    env_secret = os.getenv("JWT_SECRET") or os.getenv("BIRDSIGHT_SECRET_KEY")
    if not aws_settings.is_aws_enabled:
        return env_secret or fallback

    try:
        client = get_cached_client("secretsmanager")
        resp = client.get_secret_value(SecretId=aws_settings.jwt_secret_name)
        raw = resp.get("SecretString", "")
        if raw.startswith("{"):
            parsed = json.loads(raw)
            secret = parsed.get("jwt_secret") or parsed.get("secret")
            if secret:
                return str(secret)
        if raw:
            return raw
    except Exception as exc:
        logger.warning(
            "Secrets Manager lookup failed for '%s': %s",
            aws_settings.jwt_secret_name,
            exc,
        )
        if env_secret:
            return env_secret
        raise
    return env_secret or fallback


def get_ssm_parameter(name: str, default: str | None = None, *, decrypt: bool = True) -> str | None:
    """Fetch a configuration parameter from SSM Parameter Store when AWS mode is active."""
    if not aws_settings.is_aws_enabled:
        return default
    try:
        client = get_cached_client("ssm")
        resp = client.get_parameter(Name=name, WithDecryption=decrypt)
        return str(resp["Parameter"]["Value"])
    except Exception as exc:
        logger.warning("SSM parameter lookup failed for '%s': %s", name, exc)
        return default
