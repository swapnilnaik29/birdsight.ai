#!/usr/bin/env bash
set -euo pipefail

ENDPOINT="${LOCALSTACK_ENDPOINT:-http://localhost:4566}"
REGION="${AWS_REGION:-ap-south-1}"
PREFIX="${DYNAMODB_TABLE_NAME:-birdsight}"

create_if_missing() {
  local name="$1"
  shift
  if ! aws --endpoint-url="$ENDPOINT" --region="$REGION" dynamodb describe-table --table-name "$name" >/dev/null 2>&1; then
    aws --endpoint-url="$ENDPOINT" --region="$REGION" dynamodb create-table --table-name "$name" --billing-mode PAY_PER_REQUEST "$@" >/dev/null
    echo "[init] Created DynamoDB table '${name}'."
  fi
}

create_if_missing "${PREFIX}-users" \
  --attribute-definitions AttributeName=id,AttributeType=S AttributeName=email,AttributeType=S \
  --key-schema AttributeName=id,KeyType=HASH \
  --global-secondary-indexes '[{"IndexName":"email-index","KeySchema":[{"AttributeName":"email","KeyType":"HASH"}],"Projection":{"ProjectionType":"ALL"}}]'

create_if_missing "${PREFIX}-discoveries" \
  --attribute-definitions AttributeName=user_id,AttributeType=S AttributeName=species_code,AttributeType=S \
  --key-schema AttributeName=user_id,KeyType=HASH AttributeName=species_code,KeyType=RANGE

create_if_missing "${PREFIX}-sightings" \
  --attribute-definitions \
    AttributeName=id,AttributeType=S \
    AttributeName=species_code,AttributeType=S \
    AttributeName=observed_at,AttributeType=S \
    AttributeName=user_id,AttributeType=S \
    AttributeName=geohash_prefix,AttributeType=S \
  --key-schema AttributeName=id,KeyType=HASH \
  --global-secondary-indexes '[
    {"IndexName":"species-time-index","KeySchema":[{"AttributeName":"species_code","KeyType":"HASH"},{"AttributeName":"observed_at","KeyType":"RANGE"}],"Projection":{"ProjectionType":"ALL"}},
    {"IndexName":"user-time-index","KeySchema":[{"AttributeName":"user_id","KeyType":"HASH"},{"AttributeName":"observed_at","KeyType":"RANGE"}],"Projection":{"ProjectionType":"ALL"}},
    {"IndexName":"geohash-index","KeySchema":[{"AttributeName":"geohash_prefix","KeyType":"HASH"},{"AttributeName":"observed_at","KeyType":"RANGE"}],"Projection":{"ProjectionType":"ALL"}}
  ]'

create_if_missing "${PREFIX}-hear-sessions" \
  --attribute-definitions AttributeName=user_id,AttributeType=S AttributeName=created_at,AttributeType=S \
  --key-schema AttributeName=user_id,KeyType=HASH AttributeName=created_at,KeyType=RANGE

create_if_missing "${PREFIX}-user-badges" \
  --attribute-definitions AttributeName=user_id,AttributeType=S AttributeName=badge_code,AttributeType=S \
  --key-schema AttributeName=user_id,KeyType=HASH AttributeName=badge_code,KeyType=RANGE

create_if_missing "${PREFIX}-inference-jobs" \
  --attribute-definitions AttributeName=job_id,AttributeType=S \
  --key-schema AttributeName=job_id,KeyType=HASH

echo "[init] DynamoDB tables ready."
