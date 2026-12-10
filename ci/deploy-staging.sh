#!/usr/bin/env bash
# Only manages the isolated aurelia-staging ECS service; never updates the four original services.
set +x
set -Eeuo pipefail
: "${AWS_SHARED_CREDENTIALS_FILE:?Jenkins credential required}"
export AWS_PAGER=""
cluster=hotel-reservation-cluster
service=aurelia-staging
sg=sg-0dfe99cf4c1ca2091
aws_cli() { aws --profile default --region us-east-1 "$@"; }
[[ "$(aws_cli sts get-caller-identity --query Account --output text)" == 250010902793 ]]
mkdir -p release-evidence
log=release-evidence/staging-deploy.txt
: > "$log"
say() { echo "$*" | tee -a "$log"; }
sg_json="$(aws_cli ec2 describe-security-groups --group-ids "$sg")"
jq -e '.SecurityGroups | length==1 and .[0].VpcId=="vpc-019cdfe7b43966a57" and .[0].GroupName=="aurelia-staging-sg" and (.[0].IpPermissions|length==0)' <<< "$sg_json" >/dev/null
network="$(aws_cli ecs describe-services --cluster "$cluster" --services frontend-service --query 'services[0].networkConfiguration' --output json | jq -ce --arg sg "$sg" '.awsvpcConfiguration |= (.securityGroups=[$sg] | .assignPublicIp="ENABLED") | select(.awsvpcConfiguration.subnets|length>0)')"
state() { aws_cli ecs describe-services --cluster "$cluster" --services "$service"; }
old="$(state)"
previous=""
existing=false
if jq -e '.services[0].status=="ACTIVE"' <<< "$old" >/dev/null; then
  existing=true
  jq -e --arg sg "$sg" '.services[0] | (.taskDefinition|contains("task-definition/aurelia-staging:")) and .networkConfiguration.awsvpcConfiguration.securityGroups==[$sg]' <<< "$old" >/dev/null
  if jq -e '.services[0] | .desiredCount==0 and .runningCount==0 and .pendingCount==0' <<< "$old" >/dev/null; then
    say "Resuming isolated staging service from zero tasks; no healthy rollback baseline."
  else
    jq -e '.services[0] | .desiredCount==1 and .runningCount==1 and .pendingCount==0 and (.deployments|length==1) and .deployments[0].rolloutState=="COMPLETED"' <<< "$old" >/dev/null
    previous="$(jq -r '.services[0].taskDefinition' <<< "$old")"
  fi
else
  jq -e '(.services|length)==0 and (.failures|length)==1 and .failures[0].reason=="MISSING"' <<< "$old" >/dev/null
fi
# Rollback exercise requires a verified existing baseline before any deployment.
if [[ "${TEST_STAGING_ROLLBACK:-false}" == true ]]; then
  [[ -n "$previous" ]]
  baseline_task="$(aws_cli ecs list-tasks --cluster "$cluster" --service-name "$service" --desired-status RUNNING --query 'taskArns[0]' --output text)"
  aws_cli ecs describe-tasks --cluster "$cluster" --tasks "$baseline_task" | jq -e --arg rev "$previous" '.tasks[0] | select(.taskDefinitionArn==$rev and .healthStatus=="HEALTHY" and any(.containers[]; .name=="api-smoke" and .exitCode==0)) | {taskArn,taskDefinitionArn,healthStatus}' | tee -a "$log"
  say "Controlled rollback exercise: healthy baseline $previous"
fi
# Revalidate the exact published digests and build provenance before registration.
while IFS=$'\t' read -r name tag digest; do
  [[ "$name" == service ]] && continue
  [[ "$tag" == "ci-$name-$(git rev-parse --short=12 HEAD)-$BUILD_NUMBER" ]]
  [[ "$(aws_cli ecr describe-images --repository-name hotel-reservation-devops --image-ids "imageTag=$tag" --query 'imageDetails[0].imageDigest' --output text)" == "$digest" ]]
done < release-evidence/ecr-publish.tsv
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
python3 ci/staging-task.py > "$tmp"
revision="$(aws_cli ecs register-task-definition --cli-input-json "file://$tmp" --query 'taskDefinition.taskDefinitionArn' --output text)"
say "Registered digest-pinned task definition: $revision"
# Verify restoration independently of the generic ECS waiter.
verify_restoration() {
  local expected="$1" current task task_state
  for ((i=1;i<=60;i++)); do
    current="$(state)" || return 1
    jq -c '.services[0] | {taskDefinition,desiredCount,runningCount,pendingCount,rolloutState:.deployments[0].rolloutState}' <<< "$current" | tee -a "$log"
    if jq -e --arg rev "$expected" '.services[0] | .taskDefinition==$rev and .desiredCount==1 and .runningCount==1 and .pendingCount==0 and (.deployments|length)==1 and .deployments[0].rolloutState=="COMPLETED"' <<< "$current" >/dev/null; then
      task="$(aws_cli ecs list-tasks --cluster "$cluster" --service-name "$service" --desired-status RUNNING --query 'taskArns[0]' --output text)" || return 1
      if [[ "$task" == arn:aws:ecs:* ]]; then
        task_state="$(aws_cli ecs describe-tasks --cluster "$cluster" --tasks "$task")" || return 1
        if jq -e --arg rev "$expected" '.tasks[0] | .taskDefinitionArn==$rev and .healthStatus=="HEALTHY" and any(.containers[]; .name=="api-smoke" and .exitCode==0)' <<< "$task_state" >/dev/null; then
          jq '.tasks[0] | {taskArn,taskDefinitionArn,healthStatus,containers:[.containers[]|{name,lastStatus,healthStatus,exitCode}]}' <<< "$task_state" | tee -a "$log"
          return 0
        fi
      fi
    fi
    sleep 10
  done
  return 1
}
rollback() {
  local rc=$?
  trap - ERR
  set +e
  say "Deployment or release gate unsuccessful; inspecting staging only."
  state | jq '.services[] | {taskDefinition,desiredCount,runningCount,deployments,events:(.events[:5])}' >> "$log"
  if [[ -n "$previous" ]]; then
    say "Requesting automatic restore of $previous"
    if aws_cli ecs update-service --cluster "$cluster" --service "$service" --task-definition "$previous" --desired-count 1 >/dev/null && verify_restoration "$previous"; then
      say "ROLLBACK VERIFIED: previous revision restored, task HEALTHY, API smoke exit 0."
    else
      say "ROLLBACK NOT VERIFIED: inspect staging service immediately."
    fi
  else
    say "No prior staging revision; scaling failed first deployment to zero."
    aws_cli ecs update-service --cluster "$cluster" --service "$service" --desired-count 0 >/dev/null
  fi
  exit "$rc"
}
trap rollback ERR
config='{"minimumHealthyPercent":100,"maximumPercent":200,"deploymentCircuitBreaker":{"enable":true,"rollback":true}}'
if [[ "$existing" == true ]]; then
  aws_cli ecs update-service --cluster "$cluster" --service "$service" --task-definition "$revision" --desired-count 1 --deployment-configuration "$config" >/dev/null
else
  aws_cli ecs create-service --cluster "$cluster" --service-name "$service" --task-definition "$revision" --desired-count 1 --launch-type FARGATE --platform-version 1.4.0 --network-configuration "$network" --deployment-configuration "$config" >/dev/null
fi
say "Waiting for ECS service stability and startup API smoke gate."
# The generic waiter can return while rolloutState is still IN_PROGRESS.
# Require the expected revision, completed rollout, healthy task and successful smoke exit.
verified=false
for ((attempt=1; attempt<=60; attempt++)); do
  current="$(state)"
  jq -c '.services[0] | {taskDefinition,desiredCount,runningCount,pendingCount,rolloutState:.deployments[0].rolloutState}' <<< "$current" | tee -a "$log"
  if jq -e --arg rev "$revision" '.services[0] | any(.deployments[]; .taskDefinition==$rev and .rolloutState=="FAILED") or (.taskDefinition!=$rev and (.deployments|length)==1 and .deployments[0].rolloutState=="COMPLETED")' <<< "$current" >/dev/null; then
    say "ECS reported failure or restoration of another revision."
    break
  fi
  if jq -e --arg rev "$revision" '.services[0] | .taskDefinition==$rev and .desiredCount==1 and .runningCount==1 and .pendingCount==0 and (.deployments|length)==1 and .deployments[0].rolloutState=="COMPLETED"' <<< "$current" >/dev/null; then
    task="$(aws_cli ecs list-tasks --cluster "$cluster" --service-name "$service" --desired-status RUNNING --query 'taskArns[0]' --output text)"
    if [[ "$task" == arn:aws:ecs:* ]]; then
      task_state="$(aws_cli ecs describe-tasks --cluster "$cluster" --tasks "$task")"
      if jq -e --arg rev "$revision" '.tasks[0] | .taskDefinitionArn==$rev and .healthStatus=="HEALTHY" and any(.containers[]; .name=="api-smoke" and .exitCode==0)' <<< "$task_state" >/dev/null; then
        jq '.services[0] | {serviceName,taskDefinition,desiredCount,runningCount,pendingCount,deployments}' <<< "$current" | tee -a "$log"
        jq '.tasks[0] | {taskArn,taskDefinitionArn,lastStatus,healthStatus,containers:[.containers[]|{name,lastStatus,healthStatus,exitCode,imageDigest}]}' <<< "$task_state" | tee -a "$log"
        verified=true
        break
      fi
    fi
  fi
  sleep 10
done
[[ "$verified" == true ]]
say "AWS staging deployment and in-task API smoke verified."
if [[ "${TEST_STAGING_ROLLBACK:-false}" == true ]]; then
  say "CONTROLLED TEST: injecting a post-deployment release gate failure; candidate itself passed health and smoke checks."
  false
fi
trap - ERR
