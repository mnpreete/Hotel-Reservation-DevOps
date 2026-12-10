# Staging validation — proposed implementation

These files are a candidate release workflow, not evidence of a successful deployment. The current Jenkinsfile remains untouched. Review the API contract, correct the application and infrastructure prerequisites, then configure an isolated Jenkins job to use Jenkinsfile.proposed. Never set ALLOW_STAGING_DEPLOY=yes on an unauthorised or production cluster.

## Prerequisites and acceptance

- Replace frontend localStorage operations with authenticated backend calls; ensure registration, login, availability and booking CRUD use the deployed API. Confirm the smoke helper matches actual payloads.
- Implement service-owned durable storage with transactional reservation conflict prevention. Confirm booking retrieval after a task replacement and across browser sessions; test concurrent booking conflicts.
- Configure stable ALB routing, private service discovery, restricted security groups, health checks, registry connectivity, sufficient rolling-update capacity, and digest-pinned baseline task definitions.
- On an isolated agent with Node 22, Docker Compose v2, AWS CLI v2 and jq, run the Jenkins job. Set the authorised staging cluster, stable SMOKE_BASE_URL, AWS_REGION (default us-east-1), and ECR_REPOSITORY (default hotel-reservation-devops). Only explicitly enable cloud publication after review.
- Run python3 ci/probe-availability.py against a stable endpoint during a release; retain measured CSV, not a simulated result.
- In disposable staging, test an intentionally unhealthy revision and verify the previous digest and revision return. Record actual outcome.
- Provide confirmed SNS_TOPIC_ARN, ALB_DIMENSION and TARGET_GROUP_DIMENSION to ci/configure-alarms.sh; test actual fault detection and notification.
- Keep actual Jenkins build logs, git commit SHA, ECR digests, ECS deployment history, redacted API results, availability CSV and alarm state transitions. A script's existence is not proof of execution.

No live AWS, Jenkins or application acceptance results are asserted by this change.

SCM polling verification for the Jenkins coursework pipeline.
