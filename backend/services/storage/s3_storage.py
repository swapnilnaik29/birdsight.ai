"""Amazon S3 / LocalStack S3 storage backend with optional SSE-KMS and presigned URLs."""

from __future__ import annotations

from typing import Any

from services.aws.clients import get_cached_client
from services.aws.config import aws_settings


class S3StorageBackend:
    def __init__(
        self,
        bucket_name: str | None = None,
        kms_key_id: str | None = None,
        client: Any | None = None,
    ) -> None:
        self.bucket_name = bucket_name or aws_settings.s3_bucket_name
        self.kms_key_id = kms_key_id if kms_key_id is not None else aws_settings.kms_key_id
        self._client = client

    @property
    def client(self) -> Any:
        if self._client is None:
            self._client = get_cached_client("s3")
        return self._client

    def put_bytes(self, key: str, data: bytes, content_type: str = "application/octet-stream") -> str:
        kwargs: dict[str, Any] = {
            "Bucket": self.bucket_name,
            "Key": key.lstrip("/"),
            "Body": data,
            "ContentType": content_type,
        }
        if self.kms_key_id:
            kwargs["ServerSideEncryption"] = "aws:kms"
            kwargs["SSEKMSKeyId"] = self.kms_key_id
        else:
            kwargs["ServerSideEncryption"] = "AES256"
        self.client.put_object(**kwargs)
        return f"s3://{self.bucket_name}/{key.lstrip('/')}"

    def get_bytes(self, key: str) -> bytes:
        resp = self.client.get_object(Bucket=self.bucket_name, Key=key.lstrip("/"))
        return resp["Body"].read()

    def exists(self, key: str) -> bool:
        try:
            self.client.head_object(Bucket=self.bucket_name, Key=key.lstrip("/"))
            return True
        except Exception:
            return False

    def delete(self, key: str) -> None:
        self.client.delete_object(Bucket=self.bucket_name, Key=key.lstrip("/"))

    def generate_presigned_download(self, key: str, expires_in: int | None = None) -> str:
        return self.client.generate_presigned_url(
            "get_object",
            Params={"Bucket": self.bucket_name, "Key": key.lstrip("/")},
            ExpiresIn=expires_in or aws_settings.presign_expiry_seconds,
        )

    def generate_presigned_upload(
        self,
        key: str,
        content_type: str = "application/octet-stream",
        expires_in: int | None = None,
    ) -> str:
        params: dict[str, Any] = {
            "Bucket": self.bucket_name,
            "Key": key.lstrip("/"),
            "ContentType": content_type,
        }
        return self.client.generate_presigned_url(
            "put_object",
            Params=params,
            ExpiresIn=expires_in or aws_settings.presign_expiry_seconds,
        )
