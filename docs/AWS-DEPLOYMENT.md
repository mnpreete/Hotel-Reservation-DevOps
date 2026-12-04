# AWS deployment runbook (to be completed in your AWS account)

This repository supplies the application and pipeline code. The following cloud resources must be created and verified in AWS before the deployment stage can run.

## 1. Region and ECR

Use the region selected by your AWS Academy lab (the Jenkinsfile default is `eu-west-2`; change it if your lab uses another region). Create these ECR repositories:

- `aurelia-frontend`
- `aurelia-user-service`
- `aurelia-hotel-service`
- `aurelia-booking-service`

The Jenkins pipeline publishes both an immutable `build-N` tag and a `latest` tag. Keep the immutable tags for traceability and rollback.

## 2. ECS/Fargate

Create an ECS cluster and four ECS services (frontend, user, hotel, booking). Create a task definition for each image. The frontend container listens on port 80; the API services listen on port 3000. Put the frontend behind an Application Load Balancer and route external traffic to it. Keep the three API services on private networking where possible.

Use `deployment/ecs-task-definition-example.json` as a starting point. Create a CloudWatch log group per service and configure each task definition's `awslogs` options. Add container health checks. The user and booking tasks need the same strong `JWT_SECRET` value supplied through a secure secret mechanism (prefer AWS Secrets Manager or SSM Parameter Store, not plaintext task-definition values).

For each ECS service, configure deployment circuit breaker with rollback enabled, minimum healthy percent 100 and maximum percent 200. Set health-check grace periods appropriately. This supports automatic rollback when a new deployment cannot reach a healthy state.

## 3. IAM

The Jenkins agent role/user needs narrowly scoped permissions for ECR authentication and image push, plus `ecs:UpdateService`, `ecs:DescribeServices`, `ecs:DescribeTaskDefinition` and any required task-definition registration permissions. ECS task execution roles need ECR image-pull and CloudWatch log-write permissions. Do not use root credentials.

## 4. Jenkins configuration

Install Git, Node.js 22+, Docker Engine/CLI with Compose v2, and AWS CLI on the Jenkins agent. Add a Jenkins Secret Text credential with ID `aws-account-id`. Configure AWS CLI credentials using an IAM role or Jenkins credential binding. Do not store keys in the repository.

Configure a Pipeline job to use the GitHub repository and `Jenkinsfile`. Set these environment variables in the job when ready to deploy:

- `DEPLOY_TO_ECS=true`
- `ECS_CLUSTER=<your-cluster-name>`
- `ECS_FRONTEND_SERVICE=<frontend-service-name>`
- `ECS_USER_SERVICE=<user-service-name>`
- `ECS_HOTEL_SERVICE=<hotel-service-name>`
- `ECS_BOOKING_SERVICE=<booking-service-name>`

The Jenkinsfile uses `eu-west-2` by default. Change `AWS_REGION` in the Jenkinsfile to match your AWS Academy region. Configure a GitHub webhook to notify Jenkins on pushes, or use Poll SCM if inbound webhooks are unavailable.

## 5. Monitoring, rollback and evidence

Open CloudWatch Logs and verify that each ECS task writes logs. Add alarms for service CPU/memory, task count and ALB 5xx/target health where available. Confirm `/healthz` and API health routes. Test a safe failing deployment in a non-production environment and verify ECS circuit-breaker rollback. Capture screenshots only after these actions actually succeed.

Manual rollback: identify the previous task-definition revision and run:

```bash
bash scripts/rollback.sh <cluster-name> <ecs-service-name> <previous-task-definition-arn> <aws-region>
```

Wait for service stability:

```bash
bash scripts/wait-for-healthy.sh <cluster-name> <ecs-service-name> <aws-region>
```

**AWS Academy note:** Some Learner Lab accounts restrict ECS, ALB, IAM, ECR or service-linked roles. Check available permissions and lab time limits before choosing this route. If ECS is unavailable, discuss an approved alternative with your lecturer rather than claiming an unperformed deployment.
