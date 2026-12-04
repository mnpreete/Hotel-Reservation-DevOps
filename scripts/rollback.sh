#!/usr/bin/env bash
# Manually restore a previously healthy ECS task-definition revision.
# Usage: scripts/rollback.sh <cluster> <service> <previous-task-definition-arn-or-family:revision> <region>
set -euo pipefail
if [ "$#" -ne 4 ]; then
  echo "Usage: $0 <cluster> <service> <previous-task-definition> <region>" >&2
  exit 1
fi
CLUSTER="$1"; SERVICE="$2"; TASK_DEFINITION="$3"; REGION="$4"
echo "Rolling ${SERVICE} back to ${TASK_DEFINITION}..."
aws ecs update-service --cluster "$CLUSTER" --service "$SERVICE" --task-definition "$TASK_DEFINITION" --region "$REGION" >/dev/null
aws ecs wait services-stable --cluster "$CLUSTER" --services "$SERVICE" --region "$REGION"
echo "Rollback completed; verify task health and application endpoints."
