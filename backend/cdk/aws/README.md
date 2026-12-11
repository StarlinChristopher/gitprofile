# GitProfile CDK — AWS

Deploys the existing Dockerized Express API (server/ on port 4174) to AWS ECS Fargate.

## Prerequisites

- AWS CLI configured: `aws configure`
- Python 3.11+ with virtualenv
- Docker (for building the api-runtime image)
- AWS CDK CLI: `npm install -g aws-cdk`

## Bootstrap (one time per account/region)

```bash
cd backend/cdk/aws
python -m venv .venv
source .venv/bin/activate  # Linux/macOS
# .venv\Scripts\activate  # Windows
pip install -r requirements.txt
cdk bootstrap aws://ACCOUNT-NUMBER/us-east-1
```

## Deploy

```bash
cdk deploy \
  -c account=123456789012 \
  -c region=us-east-1 \
  -c repo_root=../../.. \
  -c domain_name=gitprofile.example.com \
  -c certificate_arn=arn:aws:acm:us-east-1:123456789012:certificate/...
```

## What Gets Deployed

| Resource | Description |
|----------|-------------|
| VPC | Public + private subnets across 3 AZs |
| ECS Cluster | Fargate cluster named `gitprofile` |
| ECR Repository | `gitprofile` — stores the Docker image |
| ALB | Application Load Balancer on port 80 -> 4174 |
| Fargate Service | Runs the Express API (api-runtime target) |
| RDS PostgreSQL | db.t3.micro, 20GB, 7-day backups |
| Secrets Manager | GITHUB_TOKEN, OPENCLAW_GATEWAY_TOKEN |
| CloudWatch | Log group `/ecs/gitprofile` |

## Destroy

```bash
cdk destroy
```

## Notes

- The `backend/app/README.md` prohibits adding a second backend. This CDK
  provisions infrastructure for the **existing** Express API only.
- Build the Docker image locally first: `docker build -t gitprofile:local --target api-runtime .`
- Push to ECR: `aws ecr get-login-password | docker login ...`
