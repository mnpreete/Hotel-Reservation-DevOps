# Architecture and design decisions

## Microservices

1. **User Service** owns guest registration, login and identity records. Passwords use Node.js `crypto.scryptSync` with a per-user random salt. Successful login returns an HMAC-SHA256 signed bearer token with an eight-hour expiry.
2. **Hotel Service** owns the room catalogue and exposes room/availability queries. It asks Booking Service for date-overlap counts rather than maintaining a second copy of reservation data.
3. **Booking Service** owns reservations. It validates token identity, validates room/date/guest constraints, enforces room inventory, and provides create/read/update/cancel operations.

Each service runs as a separate container and has a separate responsibility. User and booking records use separate named Docker volumes. The hotel catalogue is currently configuration in the hotel service. For production scale, use managed database storage with per-service schemas or databases and backups.

## Availability rule

Two stays overlap when `newCheckIn < existingCheckOut` and `newCheckOut > existingCheckIn`. This allows one guest to check out on the same date another guest checks in. The Booking Service repeats the availability check during create/update to avoid relying only on a prior read.

## Local deployment

Docker Compose builds one Nginx frontend/API gateway and three Node.js service containers. The frontend Nginx serves the existing static UI and reverse-proxies `/api/users/`, `/api/hotels/` and `/api/bookings` to the corresponding service. Container health checks are used as startup dependencies.

## Cloud deployment choice

Amazon ECS/Fargate is proposed instead of a single-container Elastic Beanstalk deployment because the application contains multiple independently deployable services. Amazon ECR stores one image per service. ECS rolling deployments and deployment circuit-breaker rollback support availability and recovery. CloudWatch receives container logs through the `awslogs` log driver. This is the proposed target architecture; it is not evidence that AWS resources have already been provisioned.
