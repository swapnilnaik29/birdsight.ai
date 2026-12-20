#!/usr/bin/env bash
set -euo pipefail

ENDPOINT="${LOCALSTACK_ENDPOINT:-http://localhost:4566}"
REGION="${AWS_REGION:-ap-south-1}"
SM_NAME="birdsight-inference-workflow"

DEFINITION='{
  "Comment": "birdsight.ai asynchronous ML inference workflow",
  "StartAt": "ValidateJob",
  "States": {
    "ValidateJob": {
      "Type": "Pass",
      "Next": "DispatchToQueue"
    },
    "DispatchToQueue": {
      "Type": "Choice",
      "Choices": [
        {"Variable": "$.kind", "StringEquals": "image", "Next": "EnqueueImageJob"},
        {"Variable": "$.kind", "StringEquals": "audio", "Next": "EnqueueAudioJob"}
      ],
      "Default": "MarkFailed"
    },
    "EnqueueImageJob": {
      "Type": "Pass",
      "Next": "Complete"
    },
    "EnqueueAudioJob": {
      "Type": "Pass",
      "Next": "Complete"
    },
    "Complete": {
      "Type": "Succeed"
    },
    "MarkFailed": {
      "Type": "Fail",
      "Error": "UnsupportedJobKind"
    }
  }
}'

if ! aws --endpoint-url="$ENDPOINT" --region="$REGION" stepfunctions list-state-machines --query "stateMachines[?name=='${SM_NAME}'].stateMachineArn" --output text | grep -q "arn:"; then
  aws --endpoint-url="$ENDPOINT" --region="$REGION" stepfunctions create-state-machine \
    --name "$SM_NAME" \
    --definition "$DEFINITION" \
    --role-arn "arn:aws:iam::000000000000:role/birdsight-stepfunctions-role" >/dev/null 2>&1 || \
    echo "[init] Step Functions creation skipped (verify LocalStack edition/role support)."
fi

echo "[init] Workflow initialization finished."
