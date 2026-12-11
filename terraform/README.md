# GitProfile Terraform — AWS

Provisions AWS infrastructure for the existing Dockerized Express API
(server/ on port 4174), matching docker-compose.yml resources.

## Prerequisites

- Terraform 1.17+ installed: `winget install HashiCorp.Terraform`
- AWS CLI configured: `aws configure`
- Docker (for building and pushing the api-runtime image)

## Quick Start

```bash
cd terraform

# Copy example vars and edit
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your GitHub token and OpenClaw token

# Initialize
terraform init

# Plan
terraform plan

# Apply
terraform apply

# Build and push Docker image to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin ACCOUNT.dkr.ecr.us-east-1.amazonaws.com
docker build -t gitprofile:local --target api-runtime .
docker tag gitprofile:local ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/gitprofile:latest
docker push ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/gitprofile:latest
```

## What Gets Deployed

| Resource | Description |
|----------|-------------|
| VPC | Public + private subnets across 3 AZs |
| ECR Repository | Stores the gitprofile Docker image |
| ECS Cluster | Fargate cluster |
| ALB | Application Load Balancer (80 -> 4174) |
| Fargate Service | Express API container |
| RDS PostgreSQL | db.t3.micro, 20GB |
| Secrets Manager | GITHUB_TOKEN, OPENCLAW_GATEWAY_TOKEN |
| CloudWatch | Log group /ecs/gitprofile |

## Destroy

```bash
terraform destroy
```

## Notes

- The `backend/app/README.md` prohibits adding a second backend. This Terraform
  provisions infrastructure for the **existing** Express API only.
- Build the Docker image locally first:
  `docker build -t gitprofile:local --target api-runtime .`
