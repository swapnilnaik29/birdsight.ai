"""Local filesystem storage backend used when AWS_MODE=local."""

from __future__ import annotations

from pathlib import Path


class LocalStorageBackend:
    def __init__(self, root_dir: Path) -> None:
        self.root_dir = root_dir.resolve()
        self.root_dir.mkdir(parents=True, exist_ok=True)

    def _resolve(self, key: str) -> Path:
        clean = key.lstrip("/").replace("..", "")
        target = (self.root_dir / clean).resolve()
        if not str(target).startswith(str(self.root_dir)):
            raise ValueError("Invalid storage key path.")
        return target

    def put_bytes(self, key: str, data: bytes, content_type: str = "application/octet-stream") -> str:
        target = self._resolve(key)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        return str(target)

    def get_bytes(self, key: str) -> bytes:
        target = self._resolve(key)
        if not target.is_file():
            raise FileNotFoundError(f"Object not found in local storage: {key}")
        return target.read_bytes()

    def exists(self, key: str) -> bool:
        return self._resolve(key).is_file()

    def delete(self, key: str) -> None:
        target = self._resolve(key)
        if target.is_file():
            target.unlink()

    def generate_presigned_download(self, key: str, expires_in: int = 900) -> str | None:
        # Local filesystem does not issue signed URLs; callers serve via FastAPI.
        return None

    def generate_presigned_upload(
        self, key: str, content_type: str = "application/octet-stream", expires_in: int = 900
    ) -> str | None:
        return None
