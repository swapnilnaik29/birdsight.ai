#!/usr/bin/env bash
set -euo pipefail

ENDPOINT="${LOCALSTACK_ENDPOINT:-http://localhost:4566}"
REGION="${AWS_REGION:-ap-south-1}"
IMG_Q="${IMAGE_QUEUE_NAME:-birdsight-image-inference}"
AUD_Q="${AUDIO_QUEUE_NAME:-birdsight-audio-inference}"
IMG_DLQ="${IMAGE_DLQ_NAME:-birdsight-image-inference-dlq}"
AUD_DLQ="${AUDIO_DLQ_NAME:-birdsight-audio-inference-dlq}"

IMG_DLQ_URL=$(aws --endpoint-url="$ENDPOINT" --region="$REGION" sqs create-queue --queue-name "$IMG_DLQ" --query QueueUrl --output text)
AUD_DLQ_URL=$(aws --endpoint-url="$ENDPOINT" --region="$REGION" sqs create-queue --queue-name "$AUD_DLQ" --query QueueUrl --output text)

IMG_DLQ_ARN=$(aws --endpoint-url="$ENDPOINT" --region="$REGION" sqs get-queue-attributes --queue-url "$IMG_DLQ_URL" --attribute-names QueueArn --query Attributes.QueueArn --output text)
AUD_DLQ_ARN=$(aws --endpoint-url="$ENDPOINT" --region="$REGION" sqs get-queue-attributes --queue-url "$AUD_DLQ_URL" --attribute-names QueueArn --query Attributes.QueueArn --output text)

aws --endpoint-url="$ENDPOINT" --region="$REGION" sqs create-queue \
  --queue-name "$IMG_Q" \
  --attributes "{\"VisibilityTimeout\":\"120\",\"RedrivePolicy\":\"{\\\"deadLetterTargetArn\\\":\\\"${IMG_DLQ_ARN}\\\",\\\"maxReceiveCount\\\":\\\"3\\\"}\"}" >/dev/null

aws --endpoint-url="$ENDPOINT" --region="$REGION" sqs create-queue \
  --queue-name "$AUD_Q" \
  --attributes "{\"VisibilityTimeout\":\"120\",\"RedrivePolicy\":\"{\\\"deadLetterTargetArn\\\":\\\"${AUD_DLQ_ARN}\\\",\\\"maxReceiveCount\\\":\\\"3\\\"}\"}" >/dev/null

echo "[init] SQS queues and DLQs ready."
