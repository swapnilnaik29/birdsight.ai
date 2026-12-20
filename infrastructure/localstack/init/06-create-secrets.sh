#!/usr/bin/env bash
set -euo pipefail

ENDPOINT="${LOCALSTACK_ENDPOINT:-http://localhost:4566}"
REGION="${AWS_REGION:-ap-south-1}"
SECRET_NAME="${JWT_SECRET_NAME:-birdsight/jwt-secret}"
LOCAL_JWT="${JWT_SECRET:-localstack-dev-only-change-me}"

if ! aws --endpoint-url="$ENDPOINT" --region="$REGION" secretsmanager describe-secret --secret-id "$SECRET_NAME" >/dev/null 2>&1; then
  aws --endpoint-url="$ENDPOINT" --region="$REGION" secretsmanager create-secret \
    --name "$SECRET_NAME" \
    --secret-string "{\"jwt_secret\":\"${LOCAL_JWT}\"}" >/dev/null
fi

aws --endpoint-url="$ENDPOINT" --region="$REGION" ssm put-parameter \
  --name "/birdsight/public_coord_precision" \
  --value "0.05" \
  --type String \
  --overwrite >/dev/null

aws --endpoint-url="$ENDPOINT" --region="$REGION" ssm put-parameter \
  --name "/birdsight/sensitive_delay_hours" \
  --value "24" \
  --type String \
  --overwrite >/dev/null

aws --endpoint-url="$ENDPOINT" --region="$REGION" logs create-log-group --log-group-name "/birdsight/backend" 2>/dev/null || true
aws --endpoint-url="$ENDPOINT" --region="$REGION" logs create-log-group --log-group-name "/birdsight/image-worker" 2>/dev/null || true
aws --endpoint-url="$ENDPOINT" --region="$REGION" logs create-log-group --log-group-name "/birdsight/audio-worker" 2>/dev/null || true

echo "[init] Secrets Manager, SSM parameters, and CloudWatch log groups ready."
