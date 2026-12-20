"""Storage backend factory switching seamlessly between local disk and S3."""

from __future__ import annotations

from pathlib import Path

from services.aws.config import aws_settings
from services.storage.base import StorageBackend
from services.storage.local_storage import LocalStorageBackend
from services.storage.s3_storage import S3StorageBackend

_DEFAULT_LOCAL_DIR = Path(__file__).resolve().parents[2] / "assets"


def get_storage_backend() -> StorageBackend:
    if aws_settings.is_aws_enabled:
        return S3StorageBackend()
    return LocalStorageBackend(_DEFAULT_LOCAL_DIR)
