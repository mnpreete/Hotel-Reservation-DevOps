#!/usr/bin/env bash
set -euo pipefail
: "${AWS_REGION:?Set AWS_REGION}"
: "${ECS_CLUSTER:?Set ECS_CLUSTER}"
: "${ECS_FRONTEND_SERVICE:?Set ECS_FRONTEND_SERVICE}"
: "${ECS_USER_SERVICE:?Set ECS_USER_SERVICE}"
: "${ECS_HOTEL_SERVICE:?Set ECS_HOTEL_SERVICE}"
: "${ECS_BOOKING_SERVICE:?Set ECS_BOOKING_SERVICE}"

# ECS task definitions must already exist and reference the matching ECR :latest images.
# ECS starts replacement tasks and waits for service health checks before old tasks are retired.
for service in "$ECS_FRONTEND_SERVICE" "$ECS_USER_SERVICE" "$ECS_HOTEL_SERVICE" "$ECS_BOOKING_SERVICE"; do
  echo "Starting rolling deployment for ECS service: $service"
  aws ecs update-service --cluster "$ECS_CLUSTER" --service "$service" --force-new-deployment --deployment-configuration 'deploymentCircuitBreaker={enable=true,rollback=true},minimumHealthyPercent=100,maximumPercent=200' --region "$AWS_REGION" >/dev/null
  aws ecs wait services-stable --cluster "$ECS_CLUSTER" --services "$service" --region "$AWS_REGION"
done
