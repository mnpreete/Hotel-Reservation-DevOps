#!/usr/bin/env bash
# Proposed AWS staging alarm configuration. Requires a confirmed SNS topic.
set -euo pipefail
[[ ${ALLOW_STAGING_DEPLOY:-} == yes ]] || { echo 'Staging authorisation required' >&2; exit 1; }
: "${ECS_CLUSTER:?Set staging cluster}"
: "${SNS_TOPIC_ARN:?Set confirmed staging SNS topic ARN}"
: "${ALB_DIMENSION:?Set ALB full name app/name/id}"
: "${TARGET_GROUP_DIMENSION:?Set frontend target group full name targetgroup/name/id}"
region=${AWS_REGION:-us-east-1}
for service in frontend-service user-service hotel-service booking-service; do
  for metric in CPUUtilization MemoryUtilization; do
    aws cloudwatch put-metric-alarm --region "$region" --alarm-name "${ECS_CLUSTER}-${service}-${metric}" \
      --namespace AWS/ECS --metric-name "$metric" --dimensions Name=ClusterName,Value="$ECS_CLUSTER" Name=ServiceName,Value="$service" \
      --statistic Average --period 60 --evaluation-periods 3 --threshold 80 --comparison-operator GreaterThanThreshold \
      --treat-missing-data missing --alarm-actions "$SNS_TOPIC_ARN"
  done
done
aws cloudwatch put-metric-alarm --region "$region" --alarm-name "${ECS_CLUSTER}-frontend-unhealthy" \
  --namespace AWS/ApplicationELB --metric-name UnHealthyHostCount --dimensions Name=LoadBalancer,Value="$ALB_DIMENSION" Name=TargetGroup,Value="$TARGET_GROUP_DIMENSION" \
  --statistic Maximum --period 60 --evaluation-periods 2 --threshold 0 --comparison-operator GreaterThanThreshold \
  --treat-missing-data breaching --alarm-actions "$SNS_TOPIC_ARN"
aws cloudwatch put-metric-alarm --region "$region" --alarm-name "${ECS_CLUSTER}-target-5xx" \
  --namespace AWS/ApplicationELB --metric-name HTTPCode_Target_5XX_Count --dimensions Name=LoadBalancer,Value="$ALB_DIMENSION" Name=TargetGroup,Value="$TARGET_GROUP_DIMENSION" \
  --statistic Sum --period 60 --evaluation-periods 2 --threshold 5 --comparison-operator GreaterThanThreshold \
  --treat-missing-data notBreaching --alarm-actions "$SNS_TOPIC_ARN"
echo 'Alarm configuration requested; inspect state and test actual notification in staging.'
