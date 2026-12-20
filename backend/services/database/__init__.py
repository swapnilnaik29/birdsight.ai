"""Repository factory switching between SQLite (local) and DynamoDB (LocalStack/AWS)."""

from __future__ import annotations

from services.aws.config import aws_settings
from services.database.base import DataRepository
from services.database.dynamo_repo import DynamoDBRepository
from services.database.sqlite_repo import SQLiteRepository


def get_repository() -> DataRepository:
    if aws_settings.is_aws_enabled:
        return DynamoDBRepository()
    return SQLiteRepository()
