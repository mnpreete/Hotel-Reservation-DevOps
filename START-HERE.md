# START HERE — Aurelia Hotel Reservation System

Follow these steps in order. Do not start AWS/Jenkins until the local application and backend tests work.

## A. Open the project

1. Extract the ZIP to a normal folder (for example `C:\Projects\hotel-reservation-main`).
2. Open that folder in VS Code (not just `index.html`).
3. Open Terminal → New Terminal. Check that the terminal path ends with `hotel-reservation-main`.

## B. Check tools

```powershell
node --version
npm --version
docker --version
docker compose version
```

Use Node.js 22 or newer and Docker Desktop with Compose v2. Start Docker Desktop before continuing.

## C. Install and test

```powershell
npm ci
npm test
```

The test command must finish with zero failures. If it fails, save the complete terminal output and fix that before deployment work.

## D. Start the complete local stack

```powershell
Copy-Item .env.example .env
# Edit .env and set JWT_SECRET to a long random local value.
docker compose up --build -d
docker compose ps
```

Open `http://localhost:8080`.

## E. Verify backend APIs

```powershell
Invoke-RestMethod http://localhost:8080/healthz
Invoke-RestMethod http://localhost:8080/api/hotels/rooms
Invoke-RestMethod 'http://localhost:8080/api/hotels/availability?room=standard&checkin=2027-02-01&checkout=2027-02-03'
```

For register/login/create booking examples, follow `docs/API.md`.

## F. Stop safely

```powershell
docker compose down
```

This keeps the named data volumes. Only use `docker compose down -v` when you intentionally want to erase all locally stored backend test data.

## G. After local verification

Continue with the coursework practicals in this order:

1. Confirm and document the microservices architecture.
2. Complete migration of the existing frontend login/booking handlers from localStorage to the backend APIs.
3. Configure GitHub webhook and Jenkins credentials.
4. Build and push the four Docker images to ECR.
5. Provision ECS/Fargate services and CloudWatch logs in AWS.
6. Enable rolling deployment and deployment circuit-breaker rollback.
7. Run successful and deliberately failing deployment tests in a safe environment.
8. Capture genuine screenshots and write the report from actual results.

Do not claim AWS deployment, zero downtime, monitoring or rollback until you have performed and evidenced those practical steps.
