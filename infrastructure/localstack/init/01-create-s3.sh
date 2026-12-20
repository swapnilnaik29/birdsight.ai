#!/usr/bin/env bash
set -euo pipefail

ENDPOINT="${LOCALSTACK_ENDPOINT:-http://localhost:4566}"
REGION="${AWS_REGION:-ap-south-1}"
BUCKET="${S3_BUCKET_NAME:-birdsight-storage}"

aws --endpoint-url="$ENDPOINT" --region="$REGION" s3api head-bucket --bucket "$BUCKET" 2>/dev/null || \
  aws --endpoint-url="$ENDPOINT" --region="$REGION" s3api create-bucket \
    --bucket "$BUCKET" \
    --create-bucket-configuration LocationConstraint="$REGION"

# Seed curated 25 species thumbnails and trained head when mounted into LocalStack
if [ -d /opt/birdsight/species ]; then
  aws --endpoint-url="$ENDPOINT" --region="$REGION" s3 sync /opt/birdsight/species "s3://${BUCKET}/species/" --exclude "*.csv"
fi
if [ -f /opt/birdsight/models/image_head.joblib ]; then
  aws --endpoint-url="$ENDPOINT" --region="$REGION" s3 cp /opt/birdsight/models/image_head.joblib "s3://${BUCKET}/models/image_head.joblib"
fi
echo "[init] S3 bucket '${BUCKET}' ready."
