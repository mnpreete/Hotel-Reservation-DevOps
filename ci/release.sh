#!/usr/bin/env bash
# Proposed staging release for one ECR repository and four one-container ECS services.
# Requires integrated application and a digest-pinned healthy baseline.
set -Eeuo pipefail
: "${ALLOW_STAGING_DEPLOY:?Set only in an authorised staging job}"
[[ "$ALLOW_STAGING_DEPLOY" == yes ]] || exit 1
: "${ECS_CLUSTER:?Set authorised staging ECS cluster}"
: "${SMOKE_BASE_URL:?Set stable staging endpoint}"
: "${BUILD_NUMBER:?Run from Jenkins}"
export AWS_REGION="${AWS_REGION:-us-east-1}"
repo="${ECR_REPOSITORY:-hotel-reservation-devops}"
registry="$(aws sts get-caller-identity --query Account --output text).dkr.ecr.${AWS_REGION}.amazonaws.com"
commit="$(git rev-parse HEAD)"
services=(frontend-service user-service hotel-service booking-service)
images=(aurelia-frontend aurelia-user-service aurelia-hotel-service aurelia-booking-service)
mkdir -p release-evidence
printf 'service\tprevious_revision\tnew_revision\timage_digest\n' > release-evidence/revisions.tsv
printf '%s\n' "$commit" > release-evidence/commit.txt
tmp=$(mktemp -d)
changed=()
declare -A previous next
aws_cmd() { aws --region "$AWS_REGION" "$@"; }
service_json() { aws_cmd ecs describe-services --cluster "$ECS_CLUSTER" --services "$1"; }
verify_revision() {
  local s=$1 revision=$2
  aws_cmd ecs wait services-stable --cluster "$ECS_CLUSTER" --services "$s"
  service_json "$s" | jq -e --arg revision "$revision" '.services[0] | .taskDefinition==$revision and .runningCount==.desiredCount and .desiredCount>0 and any(.deployments[]; .status=="PRIMARY" and .taskDefinition==$revision and .rolloutState=="COMPLETED")' >/dev/null
}
cleanup() {
  local rc=$? s failed=0
  trap - EXIT
  set +e
  if ((rc != 0 && ${#changed[@]} > 0)); then
    echo 'Release failed; attempting restoration of recorded revisions.' >&2
    for ((i=${#changed[@]}-1; i>=0; i--)); do
      s=${changed[i]}
      aws_cmd ecs update-service --cluster "$ECS_CLUSTER" --service "$s" --task-definition "${previous[$s]}" >/dev/null && verify_revision "$s" "${previous[$s]}" || failed=1
    done
    if ((failed == 0)); then
      SMOKE_TEST_ALLOW_WRITE=1 node ci/smoke-api.mjs || failed=1
    fi
    if ((failed)); then echo 'Restoration NOT verified; operator action required.' >&2; else echo 'Previous revisions and API smoke test verified.' >&2; fi
  fi
  rm -rf "$tmp"
  docker logout "$registry" >/dev/null 2>&1 || true
  exit "$rc"
}
trap cleanup EXIT
# Check stable baseline and immutable rollback target before any service changes.
for s in "${services[@]}"; do
  previous[$s]=$(service_json "$s" | jq -er '.services[0] | select(.deploymentController.type=="ECS") | .taskDefinition')
  verify_revision "$s" "${previous[$s]}"
  aws_cmd ecs describe-task-definition --task-definition "${previous[$s]}" --query taskDefinition > "$tmp/$s.json"
  jq -e '.containerDefinitions | length==1 and (.[0].image | test("@sha256:[0-9a-f]{64}$"))' "$tmp/$s.json" >/dev/null || { echo "Pin baseline image digest before release: $s" >&2; exit 1; }
done
SMOKE_TEST_ALLOW_WRITE=1 node ci/smoke-api.mjs
aws_cmd ecr get-login-password | docker login --username AWS --password-stdin "$registry"
for i in "${!services[@]}"; do
  s=${services[i]}; image=${images[i]}; tag="${s}-${commit:0:12}-${BUILD_NUMBER}"
  docker tag "$image:local" "$registry/$repo:$tag"
  docker push "$registry/$repo:$tag"
  digest=$(aws_cmd ecr describe-images --repository-name "$repo" --image-ids "imageTag=$tag" --query 'imageDetails[0].imageDigest' --output text)
  [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]
  # Preserve runtime settings, replace only image, and do not archive task definitions.
  jq --arg image "$registry/$repo@$digest" '.containerDefinitions[0].image=$image | del(.taskDefinitionArn,.revision,.status,.requiresAttributes,.compatibilities,.registeredAt,.registeredBy,.deregisteredAt)' "$tmp/$s.json" > "$tmp/$s-new.json"
  next[$s]=$(aws_cmd ecs register-task-definition --cli-input-json "file://$tmp/$s-new.json" --query 'taskDefinition.taskDefinitionArn' --output text)
  printf '%s\t%s\t%s\t%s\n' "$s" "${previous[$s]}" "${next[$s]}" "$digest" >> release-evidence/revisions.tsv
done
# Publish all images first; require backward-compatible service contracts.
for s in "${services[@]}"; do
  changed+=("$s")
  aws_cmd ecs update-service --cluster "$ECS_CLUSTER" --service "$s" --task-definition "${next[$s]}" --deployment-configuration 'deploymentCircuitBreaker={enable=true,rollback=true},minimumHealthyPercent=100,maximumPercent=200' >/dev/null
  verify_revision "$s" "${next[$s]}"
done
SMOKE_TEST_ALLOW_WRITE=1 node ci/smoke-api.mjs
printf '%s\n' 'All intended revisions verified; API smoke test passed.' > release-evidence/outcome.txt
