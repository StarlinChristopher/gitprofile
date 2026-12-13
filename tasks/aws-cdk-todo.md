# GitProfile AWS CDK Tasks

## Task `document-integration-boundaries`: Document the existing app locations

**Description:** Give the empty frontend and backend integration directories
small README files that point to the existing authoritative source, and keep
generated CDK output out of root Docker build contexts.

**Acceptance criteria:**

- [ ] `frontend/README.md` identifies root `src/` as the frontend source and
      explains that this directory does not duplicate app code.
- [ ] `backend/app/README.md` identifies root `server/` as the API source and
      explains that this directory does not introduce a second backend.
- [ ] `.dockerignore` excludes `backend/cdk/cdk.out/` without weakening its
      existing secret, dependency, and virtual-environment exclusions.

**Verification:**

- [ ] Review the two README paths and source references.
- [ ] Verify the ignore rule matches the generated CDK output path.
- [ ] `git diff --check`

**Dependencies:** None  
**Files likely touched:**

- `frontend/README.md`
- `backend/app/README.md`
- `.dockerignore`

**Estimated scope:** Small

## Task `create-isolated-cdk-package`: Add the local TypeScript CDK toolchain

**Description:** Create an independently installable CDK v2 package in
`backend/cdk/`, with a project-local CLI and scripts, without modifying root
application dependencies or global settings.

**Acceptance criteria:**

- [ ] The package declares compatible CDK v2 libraries, the local CDK CLI,
      TypeScript, and its test runner.
- [ ] `package-lock.json` is generated and `npm ci` works from the package.
- [ ] CDK scripts use only project-local executables; the root `package.json`
      and root lockfile are not changed for CDK dependencies.
- [ ] The package is configured to synthesize without AWS account/region
      lookups or credentials.

**Verification:**

- [ ] `npm --prefix backend/cdk ci`
- [ ] `npm --prefix backend/cdk exec cdk -- --version`
- [ ] Inspect the package diff to confirm there are no global installs or
      account/credential values.

**Dependencies:** None  
**Files likely touched:**

- `backend/cdk/package.json`
- `backend/cdk/package-lock.json`
- `backend/cdk/cdk.json`
- `backend/cdk/tsconfig.json`

**Estimated scope:** Medium

## Task `synthesize-network-foundation`: Define the preview VPC and ECS cluster

**Description:** Add the CDK app entry point and initial stack with a
two-availability-zone public-subnet VPC, no NAT gateway, an ECS cluster, and
security groups for the Nginx and API services.

**Acceptance criteria:**

- [ ] The VPC has public subnets across two availability zones and no NAT
      gateways.
- [ ] The cluster and service security groups synthesize without enabling
      public API ingress.
- [ ] The app uses no account/region context lookup and creates no live
      resources.
- [ ] CDK assertions cover the VPC/cluster and preview network shape.

**Verification:**

- [ ] `npm --prefix backend/cdk test`
- [ ] `npm --prefix backend/cdk run synth`
- [ ] Confirm synthesis succeeds without AWS credentials.

**Dependencies:** `create-isolated-cdk-package`  
**Files likely touched:**

- `backend/cdk/bin/gitprofile.ts`
- `backend/cdk/lib/gitprofile-stack.ts`
- `backend/cdk/test/gitprofile-stack.test.ts`

**Estimated scope:** Medium

## Checkpoint: Foundation

- [ ] Tasks `document-integration-boundaries`,
      `create-isolated-cdk-package`, and `synthesize-network-foundation` pass
      their verification.
- [ ] No AWS bootstrap/deployment command was run.

## Task `add-internal-api-service`: Add API image and Service Connect contract

**Description:** Add an API Fargate task/service from the existing
`api-runtime` image target. Register the internal `app:4174` endpoint for
Nginx while keeping direct internet ingress denied.

**Acceptance criteria:**

- [ ] The API Docker asset uses the repository-root Dockerfile and
      `api-runtime` target.
- [ ] ECS Service Connect exposes the API at `app:4174` for the frontend
      service.
- [ ] The API security group permits port 4174 only from the Nginx service
      security group; no public listener or broad ingress is added.
- [ ] The ECS health check matches `/healthz` and task-local cache behavior is
      documented.

**Verification:**

- [ ] Add fine-grained CDK assertions for the API image target, service
      discovery name/port, health check, and ingress rules.
- [ ] `npm --prefix backend/cdk test`
- [ ] `npm --prefix backend/cdk run synth`

**Dependencies:** `synthesize-network-foundation`  
**Files likely touched:**

- `backend/cdk/lib/gitprofile-stack.ts`
- `backend/cdk/test/gitprofile-stack.test.ts`

**Estimated scope:** Medium

## Task `add-nginx-alb-and-trusted-client-ip`: Expose the preview safely

**Description:** Add the Nginx Fargate service and public HTTP ALB using the
existing `nginx-runtime` image target. Build for the root path and retain
correct per-client rate limiting behind ALB forwarding.

**Acceptance criteria:**

- [ ] The Nginx Docker asset uses the existing target with `VITE_BASE=/` and
      `VITE_GITHUB_API_PROXY=true`.
- [ ] The ALB sends HTTP traffic only to Nginx port 8080 and uses its `/healthz`
      check; Nginx ingress is restricted to the ALB security group.
- [ ] The `app:4174` Service Connect endpoint is reachable from Nginx, and the
      API remains unavailable to direct internet ingress.
- [ ] Verify `ngx_http_realip_module` is available in the pinned Nginx image.
      Render trusted ALB subnet CIDRs using a supported mechanism, and ensure
      arbitrary client-provided `X-Forwarded-For` values cannot set the
      rate-limit key.
- [ ] Preserve the existing rate-limit rates and bursts. Document rate-limit
      state as per Nginx task and keep autoscaling disabled.
- [ ] The stack's HTTP listener and public-subnet topology are clearly
      preview-only; do not add a production HTTPS claim.

**Verification:**

- [ ] Add CDK assertions for ALB listener/target health, task ingress, service
      discovery, and the frontend root base.
- [ ] Test the rendered Nginx forwarding/rate-limit configuration; verify the
      real-IP module from the selected image or a safe image inspection.
- [ ] `npm --prefix backend/cdk test`
- [ ] `npm --prefix backend/cdk run synth`
- [ ] Build both Docker targets if the local Docker engine is available; if
      unavailable, report the exact blocker without host-level recovery.

**Dependencies:** `add-internal-api-service`  
**Files likely touched:**

- `backend/cdk/lib/gitprofile-stack.ts`
- `backend/cdk/test/gitprofile-stack.test.ts`
- `nginx/default.conf` or a supported Nginx template
- `Dockerfile` only if required by the verified config-rendering approach

**Estimated scope:** Large

## Checkpoint: Service path

- [ ] Tasks `add-internal-api-service` and
      `add-nginx-alb-and-trusted-client-ip` pass their focused tests.
- [ ] The path is ALB -> Nginx -> internal API, and API ingress is frontend-only.
- [ ] Per-client Nginx limiting uses the trusted client address after ALB
      forwarding; original rate/burst values remain unchanged.
- [ ] The frontend is built for `/`; preview HTTP is not described as
      production-ready.

## Task `document-cdk-operations`: Document local workflows and boundaries

**Description:** Add a concise CDK package guide for local installation,
credential-free tests/synthesis, Docker target builds, and the explicit
authorization boundary around AWS bootstrap/deployment.

**Acceptance criteria:**

- [ ] `backend/cdk/README.md` documents the local install, test, and synth
      commands.
- [ ] The guide states that synth/tests need no AWS credentials and that
      bootstrap/deploy are mutating actions not run in this work.
- [ ] The guide states HTTP is preview-only and production needs domain/TLS.
- [ ] Optional GitHub token and external vLLM requirements are described
      without including values or credentials.

**Verification:**

- [ ] Compare the documented commands with `backend/cdk/package.json`.
- [ ] Review for account IDs, tokens, secret values, and unsupported
      production claims.
- [ ] `git diff --check`

**Dependencies:** `add-nginx-alb-and-trusted-client-ip`  
**Files likely touched:**

- `backend/cdk/README.md`

**Estimated scope:** Small

## Task `run-final-verification`: Run required repository and CDK checks

**Description:** Verify the approved spec against the synthesized stack,
container build targets, application checks, and exact worktree changes. Do not
deploy or bootstrap AWS.

**Acceptance criteria:**

- [ ] CDK fine-grained tests and synthesis pass without AWS credentials.
- [ ] Both Docker targets build, or Docker engine unavailability is recorded
      with the exact error.
- [ ] All required root lint, formatting, build, unit, and E2E checks are
      recorded as pass/fail/not run; no failure is silently replaced with a
      narrower check.
- [ ] No AWS bootstrap/deploy/resource creation occurred; generated output is
      ignored and no unrelated files were staged or modified by cleanup.
- [ ] Final diff matches the approved spec and this plan.

**Verification:**

- [ ] `npm --prefix backend/cdk test`
- [ ] `npm --prefix backend/cdk run synth`
- [ ] `docker build --target api-runtime --tag gitprofile-api:local .`
- [ ] `docker build --target nginx-runtime --build-arg VITE_BASE=/ --build-arg VITE_GITHUB_API_PROXY=true --tag gitprofile-nginx:local .`
- [ ] `npm run lint`
- [ ] `npm run prettier`
- [ ] `npm run build`
- [ ] `npm run test:unit`
- [ ] `npm run test:e2e`
- [ ] Inspect `git status --short` and the task-specific diff.

**Dependencies:** `document-integration-boundaries`,
`create-isolated-cdk-package`, `synthesize-network-foundation`,
`add-internal-api-service`, `add-nginx-alb-and-trusted-client-ip`,
`document-cdk-operations`  
**Files likely touched:** None; verification only.

**Estimated scope:** Medium

## Checkpoint: Complete

- [ ] All spec success criteria have evidence.
- [ ] Open production deployment requirements remain explicit.
- [ ] Ready for implementation review.
