#!/usr/bin/env bash
set -euo pipefail

ENDPOINT="${LOCALSTACK_ENDPOINT:-http://localhost:4566}"
REGION="${AWS_REGION:-ap-south-1}"

aws --endpoint-url="$ENDPOINT" --region="$REGION" sns create-topic --name birdsight-ops-alerts >/dev/null
echo "[init] SNS topic 'birdsight-ops-alerts' ready."
