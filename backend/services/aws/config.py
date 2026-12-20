"""Environment-based AWS and LocalStack configuration.

Supports three operating modes controlled by ``AWS_MODE``:
- ``local`` (default): existing SQLite + local filesystem + env JWT secret. Zero AWS calls.
- ``localstack``: AWS SDK calls directed at ``LOCALSTACK_ENDPOINT`` (or per-service overrides).
- ``aws``: real AWS endpoints using standard IAM role / credential chain.
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path
from typing import Literal

REPO_ROOT = Path(__file__).resolve().parents[3]
AwsMode = Literal["local", "localstack", "aws"]


def _load_env_file(path: Path) -> None:
    if not path.is_file():
        return
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        k = k.strip()
        v = v.strip().strip('"').strip("'")
        if k and k not in os.environ:
            os.environ[k] = v


_load_env_file(REPO_ROOT / ".env")
_load_env_file(REPO_ROOT / "backend" / ".env")


@dataclass(frozen=True)
class AwsSettings:
    app_env: str = field(default_factory=lambda: os.getenv("APP_ENV", "development"))
    aws_mode: AwsMode = field(
        default_factory=lambda: _normalize_mode(os.getenv("AWS_MODE", "local"))
    )
    region: str = field(default_factory=lambda: os.getenv("AWS_REGION", "ap-south-1"))
    localstack_endpoint: str | None = field(
        default_factory=lambda: os.getenv("LOCALSTACK_ENDPOINT") or None
    )

    # Optional per-service endpoint overrides (host vs Docker container networking)
    dynamodb_endpoint: str | None = field(
        default_factory=lambda: os.getenv("DYNAMODB_ENDPOINT") or None
    )
    s3_endpoint: str | None = field(
        default_factory=lambda: os.getenv("S3_ENDPOINT") or None
    )
    sqs_endpoint: str | None = field(
        default_factory=lambda: os.getenv("SQS_ENDPOINT") or None
    )
    sns_endpoint: str | None = field(
        default_factory=lambda: os.getenv("SNS_ENDPOINT") or None
    )
    eventbridge_endpoint: str | None = field(
        default_factory=lambda: os.getenv("EVENTBRIDGE_ENDPOINT") or None
    )
    secrets_manager_endpoint: str | None = field(
        default_factory=lambda: os.getenv("SECRETS_MANAGER_ENDPOINT") or None
    )
    kms_endpoint: str | None = field(
        default_factory=lambda: os.getenv("KMS_ENDPOINT") or None
    )
    ssm_endpoint: str | None = field(
        default_factory=lambda: os.getenv("SSM_ENDPOINT") or None
    )
    stepfunctions_endpoint: str | None = field(
        default_factory=lambda: os.getenv("STEPFUNCTIONS_ENDPOINT") or None
    )
    cloudwatch_endpoint: str | None = field(
        default_factory=lambda: os.getenv("CLOUDWATCH_ENDPOINT") or None
    )
    logs_endpoint: str | None = field(
        default_factory=lambda: os.getenv("CLOUDWATCH_LOGS_ENDPOINT") or None
    )

    # Resource names (all use consistent birdsight- prefix)
    dynamodb_table_prefix: str = field(
        default_factory=lambda: os.getenv("DYNAMODB_TABLE_NAME", "birdsight")
    )
    s3_bucket_name: str = field(
        default_factory=lambda: os.getenv("S3_BUCKET_NAME", "birdsight-storage")
    )
    image_queue_name: str = field(
        default_factory=lambda: os.getenv("IMAGE_QUEUE_NAME", "birdsight-image-inference")
    )
    audio_queue_name: str = field(
        default_factory=lambda: os.getenv("AUDIO_QUEUE_NAME", "birdsight-audio-inference")
    )
    image_dlq_name: str = field(
        default_factory=lambda: os.getenv("IMAGE_DLQ_NAME", "birdsight-image-inference-dlq")
    )
    audio_dlq_name: str = field(
        default_factory=lambda: os.getenv("AUDIO_DLQ_NAME", "birdsight-audio-inference-dlq")
    )
    sns_alerts_topic_arn: str | None = field(
        default_factory=lambda: os.getenv("SNS_ALERTS_TOPIC_ARN") or None
    )
    event_bus_name: str = field(
        default_factory=lambda: os.getenv("EVENT_BUS_NAME", "birdsight-events")
    )
    jwt_secret_name: str = field(
        default_factory=lambda: os.getenv("JWT_SECRET_NAME", "birdsight/jwt-secret")
    )
    kms_key_id: str | None = field(
        default_factory=lambda: os.getenv("KMS_KEY_ID") or None
    )
    state_machine_arn: str | None = field(
        default_factory=lambda: os.getenv("INFERENCE_STATE_MACHINE_ARN") or None
    )
    cloudwatch_namespace: str = field(
        default_factory=lambda: os.getenv("CLOUDWATCH_NAMESPACE", "BirdSightAI")
    )
    cloudwatch_log_group: str = field(
        default_factory=lambda: os.getenv("CLOUDWATCH_LOG_GROUP", "/birdsight/backend")
    )
    presign_expiry_seconds: int = field(
        default_factory=lambda: int(os.getenv("S3_PRESIGN_EXPIRY_SECONDS", "900"))
    )
    sqs_visibility_timeout: int = field(
        default_factory=lambda: int(os.getenv("SQS_VISIBILITY_TIMEOUT", "120"))
    )

    @property
    def is_aws_enabled(self) -> bool:
        return self.aws_mode in {"localstack", "aws"}

    @property
    def is_localstack(self) -> bool:
        return self.aws_mode == "localstack"

    def endpoint_for(self, service: str) -> str | None:
        if self.aws_mode == "aws":
            return None
        mapping = {
            "dynamodb": self.dynamodb_endpoint,
            "s3": self.s3_endpoint,
            "sqs": self.sqs_endpoint,
            "sns": self.sns_endpoint,
            "events": self.eventbridge_endpoint,
            "secretsmanager": self.secrets_manager_endpoint,
            "kms": self.kms_endpoint,
            "ssm": self.ssm_endpoint,
            "stepfunctions": self.stepfunctions_endpoint,
            "cloudwatch": self.cloudwatch_endpoint,
            "logs": self.logs_endpoint,
        }
        return mapping.get(service) or self.localstack_endpoint


def _normalize_mode(raw: str) -> AwsMode:
    val = raw.strip().lower()
    if val in {"localstack", "aws"}:
        return val  # type: ignore[return-value]
    return "local"


aws_settings = AwsSettings()
