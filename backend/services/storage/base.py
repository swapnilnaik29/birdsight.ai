"""Storage backend protocol and shared key/validation helpers."""

from __future__ import annotations

from pathlib import Path
from typing import Protocol

ALLOWED_IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}
ALLOWED_AUDIO_EXTS = {".wav", ".mp3", ".ogg", ".flac", ".m4a", ".aac", ".webm", ".3gp"}
MAX_IMAGE_BYTES = 20 * 1024 * 1024
MAX_AUDIO_BYTES = 50 * 1024 * 1024


def build_species_key(species_code: str, ext: str = ".jpg") -> str:
    safe = Path(species_code).name.strip()
    return f"species/{safe}{ext.lower()}"


def build_upload_key(kind: str, job_id: str, ext: str) -> str:
    folder = "images" if kind == "image" else "audio"
    return f"uploads/{folder}/{job_id}{ext.lower()}"


def build_model_key(filename: str) -> str:
    return f"models/{Path(filename).name}"


def validate_upload(data: bytes, filename: str, kind: str) -> str:
    ext = Path(filename).suffix.lower()
    if kind == "image":
        if ext not in ALLOWED_IMAGE_EXTS:
            raise ValueError(f"Unsupported image extension '{ext}'.")
        if not data or len(data) > MAX_IMAGE_BYTES:
            raise ValueError("Image file is empty or exceeds 20 MB limit.")
    elif kind == "audio":
        if ext not in ALLOWED_AUDIO_EXTS:
            raise ValueError(f"Unsupported audio extension '{ext}'.")
        if not data or len(data) > MAX_AUDIO_BYTES:
            raise ValueError("Audio file is empty or exceeds 50 MB limit.")
    else:
        raise ValueError(f"Unknown upload kind: {kind}")
    return ext


class StorageBackend(Protocol):
    def put_bytes(self, key: str, data: bytes, content_type: str = "application/octet-stream") -> str:
        ...

    def get_bytes(self, key: str) -> bytes:
        ...

    def exists(self, key: str) -> bool:
        ...

    def delete(self, key: str) -> None:
        ...

    def generate_presigned_download(self, key: str, expires_in: int = 900) -> str | None:
        ...

    def generate_presigned_upload(
        self, key: str, content_type: str = "application/octet-stream", expires_in: int = 900
    ) -> str | None:
        ...
