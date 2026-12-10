#!/usr/bin/env bash
# Run a disposable stack on its own network without claiming the live demo's port.
set -euo pipefail
project="aurelia-ci-$(node -e 'process.stdout.write(require("node:crypto").randomBytes(6).toString("hex"))')"
export JWT_SECRET="$(node -e 'process.stdout.write(require("node:crypto").randomBytes(32).toString("hex"))')"
compose=(docker compose -p "$project" -f docker-compose.yml -f ci/compose.ci.yml)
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
# Run the existing API test inside a Node container on the CI network.
# localhost in the Jenkins controller is not the Docker host.
"${compose[@]}" exec -T -e SMOKE_BASE_URL=http://frontend:80 -e SMOKE_TEST_ALLOW_WRITE=1 booking-service node --input-type=module - < ci/smoke-api.mjs
echo "Isolated container and API verification passed for $project"
