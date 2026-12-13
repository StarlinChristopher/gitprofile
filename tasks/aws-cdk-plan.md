# Implementation Plan: GitProfile AWS CDK Deployment

Source spec: [`../spec/SPEC-aws-cdk-deployment.md`](../spec/SPEC-aws-cdk-deployment.md)

## Overview

Add a separately managed TypeScript CDK v2 package that synthesizes an
ALB-to-Nginx-to-API ECS/Fargate deployment using the existing root Dockerfile.
Keep app source in `src/` and `server/`, preserve the Nginx/API contract and
per-task runtime state, and avoid all AWS-mutating operations.

The existing `tasks/plan.md` and `tasks/todo.md` belong to the agent-tooling
work. This CDK effort uses `tasks/aws-cdk-plan.md` and
`tasks/aws-cdk-todo.md`; do not replace or merge the existing files.

## Architecture decisions

- Isolate CDK dependencies and scripts in `backend/cdk/`; do not modify the
  root frontend dependency graph or install global tools.
- Use the existing `api-runtime` and `nginx-runtime` Docker targets as
  repository-root Docker image assets.
- Build the frontend for the ALB root path (`VITE_BASE=/`) and retain API
  proxying through Nginx.
- Use one ECS service for each container, with an internal Service Connect
  contract of `app:4174`; expose only Nginx through the ALB.
- Use a two-AZ public-subnet preview without NAT. Security groups restrict
  Nginx ingress to the ALB and API ingress to Nginx. HTTP is preview-only.
- Preserve the current Nginx per-client limits and API cache as per-task state.
  Correctly restore the client IP from ALB-forwarded headers, trusting only
  the ALB network path.
- Synthesize and test offline. Do not bootstrap, deploy, create resources, or
  configure credentials.

## Dependency graph

```text
Integration boundary docs / Docker context ignore ─────────┐
                                                          ├─> CDK package
CDK package manifest and local CLI ─> VPC/cluster/SGs ─> API service
                                                    └────> Nginx + ALB
                                                            │
                                                            v
                                                    docs and full checks
```

The integration documentation and package setup are independent. Infrastructure
builds bottom-up: network/cluster, internal API contract, then public frontend
and ALB. The trusted-proxy and image-module check is an early stop condition for
the public frontend task.

## Task list

Detailed acceptance criteria, verification, dependencies, and likely files are
in [`aws-cdk-todo.md`](aws-cdk-todo.md).

### Phase 1: Repository and CDK foundation

- [ ] `document-integration-boundaries`
- [ ] `create-isolated-cdk-package`
- [ ] `synthesize-network-foundation`

### Checkpoint: Foundation

- [ ] Existing app source remains authoritative and Docker context excludes
      generated CDK output.
- [ ] CDK package installs locally and synthesizes the VPC/cluster without
      AWS credentials or context lookups.
- [ ] No changes were made to the agent-tooling plan or task list.

### Phase 2: Service path and ALB preview

- [ ] `add-internal-api-service`
- [ ] `add-nginx-alb-and-trusted-client-ip`

### Checkpoint: Service path

- [ ] Synthesized traffic path is ALB -> Nginx -> internal API.
- [ ] Nginx can resolve `app:4174`; API has no public ingress.
- [ ] Nginx uses the real client IP from the trusted ALB forwarding path, and
      its existing rate-limit values remain unchanged.
- [ ] Frontend assets use `/`; preview HTTP is explicitly non-production.

### Phase 3: Documentation and verification

- [ ] `document-cdk-operations`
- [ ] `run-final-verification`

### Checkpoint: Complete

- [ ] CDK unit tests and synthesis pass without AWS credentials.
- [ ] Both image targets build when the local Docker engine is available.
- [ ] Required repository checks are recorded accurately; no deployment or
      bootstrap was run.
- [ ] All spec criteria are met and the task list is ready for implementation
      review.

## Risks and mitigations

| Risk                                                                                                       | Impact | Mitigation                                                                                                                                                   |
| ---------------------------------------------------------------------------------------------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Existing Nginx image lacks `ngx_http_realip_module` or a safe supported way to render trusted proxy ranges | High   | Verify before completing the ALB task; stop and request a design decision rather than trusting arbitrary `X-Forwarded-For` or silently changing base images. |
| ALB forwarding changes the address Nginx sees                                                              | High   | Trust only ALB subnet ranges, restrict Nginx ingress to the ALB security group, and test the rendered config and synthesized ingress rules.                  |
| In-memory cache and rate-limit zones are per task                                                          | Medium | Keep one desired task per service, disable autoscaling, and document per-task scope; do not claim a globally shared limit/cache.                             |
| Public-subnet tasks and an HTTP ALB are unsuitable for production                                          | High   | Label the deployment preview-only; require domain/TLS and a separate production review before production use.                                                |
| CDK, AWS CLI, or Docker engine is unavailable                                                              | Medium | Use a project-local CDK CLI; keep synth/tests credential-free; report Docker checks blocked if the engine is unavailable.                                    |
| Existing worktree contains unrelated changes and generated artifacts                                       | High   | Touch only task-listed files, inspect exact diffs, and never stage or clean unrelated files.                                                                 |
| Full formatting or browser checks encounter prior resource/failure issues                                  | Medium | Capture the exact failure, diagnose it, and report it; do not claim success based on a narrower substitute.                                                  |

## Open questions

- AWS region, Fargate CPU/memory sizing, and deployment account must be supplied
  before a real deployment; do not hardcode them.
- Decide how optional `GITHUB_TOKEN` and external `VLLM_API_URL` values will be
  supplied at runtime without committing credentials.
- Configure a domain and TLS certificate before production exposure.
- Confirm budget and availability targets before changing service counts,
  adding NAT, or enabling autoscaling.
- CI integration for CDK tests/synthesis is not part of the approved spec; ask
  before adding it.
