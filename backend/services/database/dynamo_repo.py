"""Amazon DynamoDB / LocalStack repository implementation.

Tables (prefixed with ``DYNAMODB_TABLE_NAME``, default ``birdsight``):
- ``{prefix}-users`` (PK: ``id``, GSI ``email-index`` on ``email``)
- ``{prefix}-discoveries`` (PK: ``user_id``, SK: ``species_code`` — enforces uniqueness)
- ``{prefix}-sightings`` (PK: ``id``, GSIs: ``species-time-index``, ``user-time-index``, ``geohash-index``)
- ``{prefix}-hear-sessions`` (PK: ``user_id``, SK: ``created_at``)
- ``{prefix}-user-badges`` (PK: ``user_id``, SK: ``badge_code``)
- ``{prefix}-inference-jobs`` (PK: ``job_id``)

Geographic queries use geohash prefix indexing plus application-side Haversine
distance filtering (DynamoDB does not provide PostGIS natively).
"""

from __future__ import annotations

from datetime import datetime, timezone
from decimal import Decimal
from typing import Any

from services.aws.clients import build_boto_resource
from services.aws.config import aws_settings
from services.database.base import DuplicateEntityError
from services.database.geohash import encode_geohash, haversine_km


def _to_dynamo(value: Any) -> Any:
    if isinstance(value, float):
        return Decimal(str(value))
    if isinstance(value, dict):
        return {k: _to_dynamo(v) for k, v in value.items() if v is not None}
    if isinstance(value, list):
        return [_to_dynamo(v) for v in value]
    return value


def _from_dynamo(value: Any) -> Any:
    if isinstance(value, Decimal):
        return float(value)
    if isinstance(value, dict):
        return {k: _from_dynamo(v) for k, v in value.items()}
    if isinstance(value, list):
        return [_from_dynamo(v) for v in value]
    return value


class DynamoDBRepository:
    def __init__(self, prefix: str | None = None, resource: Any | None = None) -> None:
        self.prefix = prefix or aws_settings.dynamodb_table_prefix
        self._resource = resource

    @property
    def resource(self) -> Any:
        if self._resource is None:
            self._resource = build_boto_resource("dynamodb", aws_settings)
        return self._resource

    def _table(self, suffix: str) -> Any:
        return self.resource.Table(f"{self.prefix}-{suffix}")

    def create_user(self, user: dict[str, Any]) -> dict[str, Any]:
        item = dict(user)
        item["email"] = item["email"].strip().lower()
        existing = self.get_user_by_email(item["email"])
        if existing is not None:
            raise DuplicateEntityError("An account with this email already exists.")
        self._table("users").put_item(
            Item=_to_dynamo(item),
            ConditionExpression="attribute_not_exists(id)",
        )
        return item

    def get_user_by_email(self, email: str) -> dict[str, Any] | None:
        from boto3.dynamodb.conditions import Key

        resp = self._table("users").query(
            IndexName="email-index",
            KeyConditionExpression=Key("email").eq(email.strip().lower()),
            Limit=1,
        )
        items = resp.get("Items", [])
        return _from_dynamo(items[0]) if items else None

    def get_user_by_id(self, user_id: str) -> dict[str, Any] | None:
        resp = self._table("users").get_item(Key={"id": user_id})
        item = resp.get("Item")
        return _from_dynamo(item) if item else None

    def add_discovery(self, discovery: dict[str, Any]) -> bool:
        try:
            self._table("discoveries").put_item(
                Item=_to_dynamo(discovery),
                ConditionExpression="attribute_not_exists(user_id) AND attribute_not_exists(species_code)",
            )
            return True
        except Exception as exc:
            if "ConditionalCheckFailed" in str(exc):
                return False
            raise

    def list_discoveries(self, user_id: str) -> list[dict[str, Any]]:
        from boto3.dynamodb.conditions import Key

        resp = self._table("discoveries").query(
            KeyConditionExpression=Key("user_id").eq(user_id),
        )
        items = [_from_dynamo(i) for i in resp.get("Items", [])]
        items.sort(key=lambda x: x.get("discovered_at", ""), reverse=True)
        return items

    def delete_discovery(self, user_id: str, species_code: str) -> bool:
        resp = self._table("discoveries").delete_item(
            Key={"user_id": user_id, "species_code": species_code},
            ReturnValues="ALL_OLD",
        )
        return "Attributes" in resp

    def create_sighting(self, sighting: dict[str, Any]) -> dict[str, Any]:
        item = dict(sighting)
        if not item.get("is_sensitive") and item.get("approx_latitude") is not None and item.get("approx_longitude") is not None:
            gh = encode_geohash(float(item["approx_latitude"]), float(item["approx_longitude"]), precision=4)
            item["geohash_prefix"] = gh[:3]
            item["geohash"] = gh
        else:
            # Never store a public geohash for sensitive species.
            item["geohash_prefix"] = "PROTECTED"
            item["approx_latitude"] = None
            item["approx_longitude"] = None
        self._table("sightings").put_item(Item=_to_dynamo(item))
        return item

    def list_public_sightings(
        self,
        *,
        now_iso: str,
        species_code: str | None = None,
        limit: int = 150,
    ) -> list[dict[str, Any]]:
        from boto3.dynamodb.conditions import Attr, Key

        table = self._table("sightings")
        if species_code:
            resp = table.query(
                IndexName="species-time-index",
                KeyConditionExpression=Key("species_code").eq(species_code),
                FilterExpression=Attr("public_after").lte(now_iso),
                ScanIndexForward=False,
                Limit=limit,
            )
        else:
            resp = table.scan(
                FilterExpression=Attr("public_after").lte(now_iso),
                Limit=limit,
            )
        items = [_from_dynamo(i) for i in resp.get("Items", [])]
        items.sort(key=lambda x: x.get("observed_at", ""), reverse=True)
        return items[:limit]

    def list_user_sightings(self, user_id: str, limit: int = 100) -> list[dict[str, Any]]:
        from boto3.dynamodb.conditions import Key

        resp = self._table("sightings").query(
            IndexName="user-time-index",
            KeyConditionExpression=Key("user_id").eq(user_id),
            ScanIndexForward=False,
            Limit=limit,
        )
        return [_from_dynamo(i) for i in resp.get("Items", [])]

    def query_sightings_near(
        self,
        *,
        latitude: float,
        longitude: float,
        radius_km: float,
        now_iso: str,
    ) -> list[dict[str, Any]]:
        from boto3.dynamodb.conditions import Attr, Key

        prefix = encode_geohash(latitude, longitude, precision=3)
        resp = self._table("sightings").query(
            IndexName="geohash-index",
            KeyConditionExpression=Key("geohash_prefix").eq(prefix),
            FilterExpression=Attr("public_after").lte(now_iso),
        )
        results: list[dict[str, Any]] = []
        for raw in resp.get("Items", []):
            item = _from_dynamo(raw)
            if item.get("is_sensitive") or item.get("approx_latitude") is None or item.get("approx_longitude") is None:
                continue
            dist = haversine_km(latitude, longitude, float(item["approx_latitude"]), float(item["approx_longitude"]))
            if dist <= radius_km:
                item["distance_km"] = round(dist, 2)
                results.append(item)
        results.sort(key=lambda x: x["distance_km"])
        return results

    def record_hear_session(self, session: dict[str, Any]) -> None:
        self._table("hear-sessions").put_item(Item=_to_dynamo(session))

    def count_hear_sessions(self, user_id: str) -> int:
        from boto3.dynamodb.conditions import Key

        resp = self._table("hear-sessions").query(
            KeyConditionExpression=Key("user_id").eq(user_id),
            Select="COUNT",
        )
        return int(resp.get("Count", 0))

    def list_user_badges(self, user_id: str) -> list[dict[str, Any]]:
        from boto3.dynamodb.conditions import Key

        resp = self._table("user-badges").query(
            KeyConditionExpression=Key("user_id").eq(user_id),
        )
        return [_from_dynamo(i) for i in resp.get("Items", [])]

    def award_badge(self, user_id: str, badge_code: str, awarded_at: str) -> bool:
        try:
            self._table("user-badges").put_item(
                Item={"user_id": user_id, "badge_code": badge_code, "awarded_at": awarded_at},
                ConditionExpression="attribute_not_exists(user_id) AND attribute_not_exists(badge_code)",
            )
            return True
        except Exception as exc:
            if "ConditionalCheckFailed" in str(exc):
                return False
            raise

    def create_inference_job(self, job: dict[str, Any]) -> dict[str, Any]:
        self._table("inference-jobs").put_item(Item=_to_dynamo(job))
        return job

    def get_inference_job(self, job_id: str) -> dict[str, Any] | None:
        resp = self._table("inference-jobs").get_item(Key={"job_id": job_id})
        item = resp.get("Item")
        return _from_dynamo(item) if item else None

    def update_inference_job(
        self,
        job_id: str,
        *,
        status: str,
        result: dict[str, Any] | None = None,
        error: str | None = None,
    ) -> dict[str, Any] | None:
        now = datetime.now(timezone.utc).isoformat()
        expr = "SET #s = :s, updated_at = :u"
        names = {"#s": "status"}
        vals: dict[str, Any] = {":s": status, ":u": now}
        if result is not None:
            expr += ", #r = :r"
            names["#r"] = "result"
            vals[":r"] = _to_dynamo(result)
        if error is not None:
            expr += ", #e = :e"
            names["#e"] = "error"
            vals[":e"] = error
        self._table("inference-jobs").update_item(
            Key={"job_id": job_id},
            UpdateExpression=expr,
            ExpressionAttributeNames=names,
            ExpressionAttributeValues=vals,
        )
        return self.get_inference_job(job_id)
