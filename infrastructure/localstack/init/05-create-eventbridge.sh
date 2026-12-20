#!/usr/bin/env bash
set -euo pipefail

ENDPOINT="${LOCALSTACK_ENDPOINT:-http://localhost:4566}"
REGION="${AWS_REGION:-ap-south-1}"
BUS="${EVENT_BUS_NAME:-birdsight-events}"

aws --endpoint-url="$ENDPOINT" --region="$REGION" events create-event-bus --name "$BUS" >/dev/null 2>&1 || true

for rule in new-sighting:NewSighting new-discovery:NewDiscovery inference-completed:InferenceCompleted inference-failed:InferenceFailed; do
  name="birdsight-${rule%%:*}"
  detail_type="${rule##*:}"
  aws --endpoint-url="$ENDPOINT" --region="$REGION" events put-rule \
    --name "$name" \
    --event-bus-name "$BUS" \
    --event-pattern "{\"detail-type\":[\"${detail_type}\"]}" >/dev/null
done

echo "[init] EventBridge bus '${BUS}' and rules ready."
