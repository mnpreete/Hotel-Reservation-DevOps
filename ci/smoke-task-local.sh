#!/usr/bin/env bash
# Validate localhost routing before trying the restricted learner lab deployment.
set +x
set -euo pipefail
project="aurelia-task-ci-$(node -e 'process.stdout.write(require("node:crypto").randomBytes(6).toString("hex"))')"
export JWT_SECRET="$(node -e 'process.stdout.write(require("node:crypto").randomBytes(32).toString("hex"))')"
compose=(docker compose -p "$project" -f ci/compose.task.yml)
cleanup() {
  local rc=$?
  trap - EXIT
  "${compose[@]}" down --volumes --remove-orphans || echo "Review cleanup for $project" >&2
  exit "$rc"
}
trap cleanup EXIT
"${compose[@]}" config --quiet
"${compose[@]}" up -d --no-build --wait --wait-timeout 150
"${compose[@]}" ps
"${compose[@]}" exec -T -e SMOKE_BASE_URL=http://127.0.0.1:80 -e SMOKE_TEST_ALLOW_WRITE=1 booking-service node --input-type=module - < ci/smoke-api.mjs
echo 'Fargate-style shared-network API verification passed (local Docker only).'
