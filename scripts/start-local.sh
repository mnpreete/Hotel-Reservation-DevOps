#!/usr/bin/env bash
set -euo pipefail
if ! command -v docker >/dev/null 2>&1; then echo 'Docker is required. Install and start Docker Desktop.' >&2; exit 1; fi
if [ ! -f .env ]; then cp .env.example .env; echo 'Created .env. Change JWT_SECRET before sharing or deploying.'; fi
npm ci
npm test
docker compose up --build -d
echo 'Aurelia is starting. Open http://localhost:8080'
docker compose ps
