# Aurelia DevOps pipeline design and demonstration guide

## Pipeline flow

```text
Developer commit / push to GitHub
              |
              v
        Jenkins pipeline
              |
       Checkout source
              |
       npm ci + npm test
              |
       Docker Compose build
              |
       Authenticate to Amazon ECR
              |
   Push four versioned container images
              |
   (optional deployment stage enabled)
              |
      Update ECS/Fargate services
              |
   ECS health checks + CloudWatch logs
              |
       Deployment circuit breaker
       rolls back unhealthy rollout
```

## Components

| Component | Responsibility |
|---|---|
| Git/GitHub | Source control and commit history |
| Jenkins | Orchestrates checkout, tests, builds, image publishing and deployment |
| Node test runner | Runs original UI tests and new backend tests |
| Docker | Packages frontend and each backend microservice separately |
| Nginx | Serves the frontend and routes API requests |
| Amazon ECR | Stores versioned images for each service |
| Amazon ECS/Fargate | Runs independently deployable containers |
| CloudWatch | Receives service logs and supports alarms/diagnosis |
| ECS deployment circuit breaker | Automatically rolls back a failed rolling deployment when configured |

ECS/Fargate is selected because the application contains multiple microservices. This is an alternative to deploying one static container through Elastic Beanstalk. Confirm with the module lecturer if a particular AWS service is compulsory for your cohort.

## Jenkins setup

Create a Jenkins Pipeline job pointing to the GitHub repository and `Jenkinsfile`. Configure the Jenkins agent with Git, Node.js 22+, Docker Engine/CLI, Docker Compose v2 and AWS CLI. Add a Secret Text credential called `aws-account-id`. Give the agent a restricted IAM role or credential with ECR push and ECS deployment permissions. Create the four ECR repositories before running the pipeline.

Configure a GitHub webhook to trigger Jenkins on push (or use Poll SCM if a webhook cannot reach your Jenkins instance). The deployment stage is intentionally disabled unless `DEPLOY_TO_ECS=true` is set and the four ECS service names plus cluster are configured.

## Demonstration sequence

1. Show the GitHub repository and a new commit.
2. Show Jenkins checking out the commit.
3. Show `npm test` passing; also show the backend integration tests.
4. Show all four Docker images built and tagged with the build number.
5. Show the four image repositories in ECR.
6. Show ECS services and healthy running tasks.
7. Show the public application URL and API health checks.
8. Show CloudWatch logs from each service.
9. In a test environment, deploy a deliberately unhealthy revision and demonstrate ECS circuit-breaker rollback.
10. Show the restored healthy service and record the outcome.

## Evidence discipline

Capture actual timestamps/build numbers and screenshots from your own GitHub, Jenkins, ECR, ECS and CloudWatch consoles. A configuration file is design evidence, not proof that a cloud deployment has run. Record failed tests and failed deployments honestly, together with the fix and retest.
