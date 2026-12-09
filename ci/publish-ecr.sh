#!/usr/bin/env bash
# Publish only after the Jenkins build and isolated API verification pass.
# This script makes no ECS API calls and never overwrites the legacy build tags.
set +x
set -Eeuo pipefail
: "${BUILD_NUMBER:?Run from Jenkins}"
: "${AWS_SHARED_CREDENTIALS_FILE:?Bind the Jenkins AWS secret file}"
region=us-east-1
repo=hotel-reservation-devops
export AWS_PAGER=""
aws_cli() { aws --profile default --region "$region" "$@"; }
account="$(aws_cli sts get-caller-identity --query Account --output text)"
registry="$account.dkr.ecr.$region.amazonaws.com"
short="$(git rev-parse --short=12 HEAD)"
aws_cli ecr describe-repositories --repository-names "$repo" >/dev/null
export DOCKER_CONFIG="$(mktemp -d)"
trap 'rm -rf -- "$DOCKER_CONFIG"' EXIT
aws_cli ecr get-login-password | docker login --username AWS --password-stdin "$registry"
mkdir -p release-evidence
printf 'service\timage_tag\timage_digest\n' > release-evidence/ecr-publish.tsv
for pair in 'frontend-service aurelia-frontend' 'user-service aurelia-user-service' 'hotel-service aurelia-hotel-service' 'booking-service aurelia-booking-service'; do
    read -r service local_image <<< "$pair"
    tag="ci-$service-$short-$BUILD_NUMBER"
    uri="$registry/$repo:$tag"
    image_id="$(docker image inspect "$local_image:local" --format '{{.Id}}')"
    docker tag "$image_id" "$uri"
    docker push "$uri"
    digest="$(aws_cli ecr describe-images --repository-name "$repo" --image-ids "imageTag=$tag" --query 'imageDetails[0].imageDigest' --output text)"
    [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]
    printf '%s\t%s\t%s\n' "$service" "$tag" "$digest" | tee -a release-evidence/ecr-publish.tsv
done
echo 'ECR publication verified for all four images. ECS deployment not requested.'
