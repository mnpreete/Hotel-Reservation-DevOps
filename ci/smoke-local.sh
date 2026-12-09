#!/usr/bin/env bash
# Use an isolated Docker agent: Compose binds host port 8080.
set -euo pipefail
export COMPOSE_PROJECT_NAME="aurelia-ci-${BUILD_NUMBER:-$$}"
export JWT_SECRET="$(node -e 'process.stdout.write(require("node:crypto").randomBytes(32).toString("hex"))')"
# Remove only this disposable CI project's containers and volumes.
trap 'docker compose down --volumes --remove-orphans' EXIT
docker compose up -d --no-build --wait --wait-timeout 120
SMOKE_BASE_URL=http://127.0.0.1:8080 SMOKE_TEST_ALLOW_WRITE=1 node ci/smoke-api.mjs
