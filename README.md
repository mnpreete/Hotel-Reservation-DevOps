# Aurelia Hotel Reservation System — DevOps coursework project

Aurelia is a hotel reservation coursework application. The original responsive HTML/CSS/JavaScript website, room photography, 360-degree tours and browser demo are retained. This repository now also contains three independently runnable Node.js microservices, an Nginx API gateway, persistent local data volumes, Docker Compose, automated API tests and CI/CD/AWS deployment configuration.

> **Important implementation boundary:** The original website's existing account and booking screens still use browser `localStorage` so its current UI and behaviour remain unchanged. The new backend APIs are functional and tested, and `js/api-client.js` exposes their methods, but the original UI event handlers have not yet been migrated to use those APIs. Therefore, do not describe the current browser booking flow as database-backed until that integration is completed. The backend API can be exercised independently using the examples in `docs/API.md`.

## Architecture

```text
Browser
  |
  v
Nginx frontend (port 8080; serves existing Aurelia UI)
  |-- /api/users/*    --> User Service (port 3000 in container)
  |-- /api/hotels/*   --> Hotel Service (port 3000 in container)
  `-- /api/bookings*  --> Booking Service (port 3000 in container)
                             |-- verifies signed access token
                             `-- reads/writes its own persistent JSON store

User Service       -> user-data Docker volume
Hotel Service      -> room catalogue (service-owned configuration)
Booking Service    -> booking-data Docker volume
```

The three services are independently built containers. User and booking data are stored in separate persistent Docker volumes using atomic JSON-file writes. This keeps the local setup dependency-light and demonstrates persistence; for a production deployment, replace these file stores with managed database storage (for example Amazon RDS) and use a secrets manager. Do not present JSON-file persistence as MySQL/RDS.

## Technology stack

- Frontend: HTML5, CSS3, vanilla JavaScript (existing UI preserved)
- Backend: Node.js built-in HTTP server (no third-party runtime packages for microservices)
- Authentication: `scrypt` password hashing and HMAC-SHA256 signed access tokens
- API gateway / static web server: Nginx
- Containers: Docker and Docker Compose
- Automated tests: Node.js test runner plus the existing JSDOM-based UI tests
- CI/CD: GitHub source control and Jenkins; optional AWS CodeBuild buildspec
- AWS target: Amazon ECR + Amazon ECS/Fargate; CloudWatch Logs and ECS deployment circuit breaker

## Requirements

- Windows 10/11, macOS or Linux
- Node.js 22 or newer (Node 24 is also suitable)
- npm
- Docker Desktop with Docker Compose v2, running
- Git (for source control)

## Run in VS Code (recommended)

1. Extract the ZIP and open the `hotel-reservation-main` folder in VS Code.
2. Open **Terminal → New Terminal** at the project root.
3. Copy `.env.example` to `.env`. For local testing, the default Compose secret is accepted; replace it with a long random secret before any shared or cloud deployment.
4. Install the existing frontend test dependency and run the complete test suite:

   ```powershell
   npm ci
   npm test
   ```

5. Start all four containers:

   ```powershell
   docker compose up --build -d
   ```

6. Open the website at **http://localhost:8080**.
7. Check containers and health:

   ```powershell
   docker compose ps
   curl.exe http://localhost:8080/healthz
   curl.exe http://localhost:8080/api/hotels/rooms
   ```

The PowerShell helper scripts are also supplied:

```powershell
.\scripts\start-local.ps1
.\scripts\stop-local.ps1
```

To stop the containers without deleting saved backend data:

```powershell
docker compose down
```

To stop and delete local backend data volumes (destructive):

```powershell
docker compose down -v
```

## Backend API

The API routes are documented with request examples in [`docs/API.md`](docs/API.md). Main routes:

- `POST /api/users/register`
- `POST /api/users/login`
- `GET /api/users/me`
- `GET /api/hotels/rooms`
- `GET /api/hotels/availability?room=standard&checkin=2027-02-01&checkout=2027-02-03`
- `GET /api/bookings` (Bearer token required)
- `POST /api/bookings` (Bearer token required)
- `PUT /api/bookings/:id` (Bearer token required)
- `DELETE /api/bookings/:id` (Bearer token required)

## Automated testing

```powershell
npm test
```

The suite includes the original UI/unit tests and new backend tests covering inventory, password hashing, signed token verification, date-overlap rules, service-to-service availability, booking creation and authenticated booking retrieval. If `npm ci` cannot download JSDOM because of a network issue, the backend-only tests can still be run with:

```powershell
node --test tests/backend.test.js tests/microservices.integration.test.js
```

## CI/CD and AWS

- `Jenkinsfile`: GitHub checkout, dependency install, test gate, Docker Compose build, ECR login, versioned image push and optional ECS deployment.
- `buildspec.yml`: optional AWS CodeBuild build/test/container-publish workflow. Enable privileged mode in CodeBuild for Docker builds.
- `deployment/update-ecs-services.sh`: rolling ECS service update and wait-for-stable operation.
- `deployment/ecs-task-definition-example.json`: example task definition settings including container health check and CloudWatch log driver.
- `scripts/rollback.sh`: manual ECS task-definition rollback.
- `scripts/wait-for-healthy.sh`: wait for ECS service stability.

The AWS resources are **not created by extracting this ZIP**. Before enabling the Jenkins deployment stage, create ECR repositories, ECS cluster, task definitions and ECS services, configure CloudWatch log groups, IAM permissions and Jenkins credentials. Set the required Jenkins environment variables described in `docs/AWS-DEPLOYMENT.md`. ECS deployment circuit breaker rollback should be enabled on each service. Use HTTPS, strong secrets and private networking for a real deployment.

## Repository layout

```text
hotel-reservation-main/
├── index.html, css/, js/, images/, videos/   # original frontend and media
├── services/
│   ├── shared/                               # HTTP, storage and auth helpers
│   ├── user-service/                         # registration/login/profile
│   ├── hotel-service/                        # room catalogue/availability
│   └── booking-service/                      # reservation CRUD
├── nginx/                                    # API routing and static hosting
├── tests/                                    # original and backend tests
├── deployment/                               # ECS deployment examples/scripts
├── scripts/                                  # local start/stop and rollback
├── Dockerfile                                # frontend container
├── docker-compose.yml                        # full local stack
├── Jenkinsfile                               # CI/CD pipeline
└── buildspec.yml                             # optional CodeBuild pipeline
```

## Security and coursework honesty

- Never commit `.env`, AWS credentials, access keys, private keys or real guest data.
- Change `JWT_SECRET` to a long random secret for every non-local environment.
- The backend uses password hashing and signed tokens, but it is a coursework foundation, not a security-audited production identity platform.
- Current UI account/booking operations remain localStorage-based until the frontend is migrated to call the backend API.
- Do not claim AWS deployment, CloudWatch monitoring, zero downtime or rollback have been demonstrated until you actually configure AWS, deploy, test and capture evidence.




Temporarily skip AWS credentials check dikhna chahiye.
