$ErrorActionPreference = 'Stop'
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw 'Docker Desktop is required. Install and start it first.' }
if (-not (Test-Path .env)) { Copy-Item .env.example .env; Write-Host 'Created .env. Change JWT_SECRET before sharing or deploying.' }
npm ci
if ($LASTEXITCODE -ne 0) { throw 'npm ci failed' }
npm test
if ($LASTEXITCODE -ne 0) { throw 'Tests failed. Fix them before starting containers.' }
docker compose up --build -d
if ($LASTEXITCODE -ne 0) { throw 'Docker Compose failed' }
Write-Host 'Aurelia is starting: http://localhost:8080'
docker compose ps
