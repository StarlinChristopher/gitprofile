# GitProfile CDK — Azure (Stub)

Placeholder for Azure CDK implementation. Deploys the existing Express API
to Azure Container Apps or AKS.

## Prerequisites

- Azure CLI: `az login`
- Python 3.11+
- Azure CDK constructs (community)

## Planned Resources

| Resource | Description |
|----------|-------------|
| Resource Group | `rg-gitprofile` |
| Container Registry | ACR for the Docker image |
| Container Apps | Fargate-equivalent, port 4174 |
| PostgreSQL | Azure Database for PostgreSQL Flexible Server |
| Key Vault | GITHUB_TOKEN, OPENCLAW_GATEWAY_TOKEN |

## Status

⚠️ Stub only. Implement with `cdktf` (CDK for Terraform) or Azure-native CDK
constructs when ready.
