# GitProfile CDK — GCP (Stub)

Placeholder for GCP CDK implementation. Deploys the existing Express API
to Cloud Run or GKE.

## Prerequisites

- gcloud CLI: `gcloud auth login`
- Python 3.11+

## Planned Resources

| Resource | Description |
|----------|-------------|
| Artifact Registry | Docker image storage |
| Cloud Run | Serverless containers, port 4174 |
| Cloud SQL | PostgreSQL |
| Secret Manager | GITHUB_TOKEN, OPENCLAW_GATEWAY_TOKEN |

## Status

⚠️ Stub only. Implement with GCP-native CDK constructs when ready.
