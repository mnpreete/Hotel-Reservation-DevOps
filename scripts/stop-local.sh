#!/usr/bin/env bash
set -euo pipefail
docker compose down
echo 'Aurelia containers stopped. Persistent named volumes were kept.'
