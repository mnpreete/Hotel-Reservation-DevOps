$ErrorActionPreference = 'Stop'
docker compose down
if ($LASTEXITCODE -ne 0) { throw 'Docker Compose stop failed' }
Write-Host 'Containers stopped. Persistent volumes were kept.'
