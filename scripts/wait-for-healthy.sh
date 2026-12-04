#!/usr/bin/env bash
# Wait until an ECS service reaches a stable state.
# Usage: scripts/wait-for-healthy.sh <cluster> <service> <region>
set -euo pipefail
if [ "$#" -ne 3 ]; then
  echo "Usage: $0 <cluster> <service> <region>" >&2
  exit 1
fi
aws ecs wait services-stable --cluster "$1" --services "$2" --region "$3"
aws ecs describe-services --cluster "$1" --services "$2" --region "$3" --query 'services[0].{status:status,running:runningCount,desired:desiredCount,deployments:deployments[*].status}' --output table
