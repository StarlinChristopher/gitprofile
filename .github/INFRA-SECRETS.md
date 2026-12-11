# Infrastructure Secrets & Configuration

## Required GitHub Secrets

Configure these in **Settings → Secrets and variables → Actions** in the
[github.com/StarlinChristopher/gitprofile](https://github.com/StarlinChristopher/gitprofile) repository.

### AWS Authentication (OIDC — recommended)

| Secret | Description | Example |
|--------|-------------|---------|
| `AWS_ROLE_ARN` | IAM role ARN for GitHub Actions to assume | `arn:aws:iam::123456789012:role/github-actions-infra` |
| `AWS_ACCOUNT_ID` | AWS account ID | `123456789012` |
| `AWS_REGION` | AWS region (default: us-east-1) | `us-east-1` |

### AWS IAM Role Trust Policy

Add this trust relationship to your IAM role so GitHub Actions can assume it via OIDC:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:StarlinChristopher/gitprofile:*"
        }
      }
    }
  ]
}
```

### Application Secrets

| Secret | Description | Example |
|--------|-------------|---------|
| `GITHUB_TOKEN` | GitHub PAT with `public_repo` scope | `ghp_...` |
| `OPENCLAW_GATEWAY_TOKEN` | OpenClaw gateway auth token | `your_token_here` |
| `NETLIFY_AUTH_TOKEN` | Netlify auth token (existing deploy) | `...` |
| `NETLIFY_SITE_ID` | Netlify site ID (existing deploy) | `...` |

### Optional Secrets

| Secret | Description |
|--------|-------------|
| `DOMAIN_NAME` | Custom domain for the ALB |
| `CERTIFICATE_ARN` | ACM certificate ARN for HTTPS |

---

## Required AWS IAM Permissions

The `AWS_ROLE_ARN` needs these minimum permissions:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:*",
        "ecs:*",
        "ecr:*",
        "elasticloadbalancing:*",
        "rds:*",
        "secretsmanager:*",
        "cloudwatch:*",
        "iam:CreateRole",
        "iam:AttachRolePolicy",
        "iam:PutRolePolicy",
        "iam:PassRole",
        "logs:*",
        "route53:*",
        "acm:*"
      ],
      "Resource": "*"
    }
  ]
}
```

---

## Workflows Overview

| Workflow | Trigger | Purpose |
|----------|---------|---------|
| `.github/workflows/deploy.yml` | Push to main | Netlify site deploy (existing) |
| `.github/workflows/docker-ci.yml` | PR / Push | Docker Compose smoke test (existing) |
| `.github/workflows/test-deploy.yml` | PR / Push | Full test + gateway image build (existing) |
| `.github/workflows/terraform.yml` | PR / Push | Terraform plan (PR) / apply (main) |
| `.github/workflows/cdk.yml` | PR / Push | CDK synth (PR) / deploy (main) |
| `.github/workflows/docker-ecr.yml` | PR / Push | Build + push Docker image to ECR |
| `.github/workflows/infrastructure.yml` | Push to main | Combined pipeline: Docker → Terraform/CDK → Notify |

---

## Deployment Flow (main branch push)

```
1. Docker image built → pushed to ECR  (docker-ecr.yml)
2. Terraform apply provisions infra   (terraform.yml)
3. AWS CDK deploys ECS service        (cdk.yml)
4. Notification posted                (infrastructure.yml → notify)
```

---

## Local Testing

### Terraform
```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your tokens
terraform init
terraform plan
terraform apply
```

### AWS CDK
```bash
cd backend/cdk/aws
python -m venv .venv
.venv\Scripts\activate  # Windows
pip install -r requirements.txt
npm install -g aws-cdk
cdk bootstrap aws://ACCOUNT/us-east-1
cdk synth
cdk deploy --require-approval never
```

### Docker Image
```bash
docker build -t gitprofile:local --target api-runtime .
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin ACCOUNT.dkr.ecr.us-east-1.amazonaws.com
docker tag gitprofile:local ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/gitprofile:latest
docker push ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/gitprofile:latest
```
