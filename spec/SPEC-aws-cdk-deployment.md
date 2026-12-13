# Spec: GitProfile AWS CDK Deployment — V1

**Module ID:** `aws-cdk-deployment`  
**Status:** Proposed  
**Intent:** [`../docs/intent/aws-cdk-deployment.md`](../docs/intent/aws-cdk-deployment.md)

## Objective

Provide a locally testable, TypeScript AWS CDK v2 application that can synthesize
an ECS/Fargate deployment for GitProfile's existing Nginx frontend and Node API
behind an Application Load Balancer (ALB). Preserve the current source layout
and runtime behavior without deploying or bootstrapping AWS resources.

## Approved decisions

- Use AWS CDK v2 with TypeScript in an isolated `backend/cdk/` package.
- Build from the repository-root `Dockerfile` using its existing
  `nginx-runtime` and `api-runtime` targets; do not create replacement app
  implementations.
- Run separate ECS/Fargate services for Nginx and the API. Public requests go
  through the ALB to Nginx; Nginx must continue to reach the API at
  `app:4174`, using private service discovery such as ECS Service Connect.
- For a temporary preview, allow an HTTP ALB and public-subnet Fargate tasks.
  Task security groups must accept inbound traffic only from the ALB (Nginx)
  or frontend service (API), respectively. This is not production-ready;
  HTTPS/domain configuration is deferred.
- Keep vLLM external and optional; do not provision GPUs or model services.
- Preserve the current Nginx rate-limit values and API cache behavior. Keep
  service counts at one in V1 and do not add autoscaling or shared cache/token
  infrastructure.
- Do not deploy, bootstrap, create AWS resources, or configure credentials.

## Current architecture and constraints

- The React/Vite app lives in root `src/`; the API lives in root `server/`.
- `Dockerfile` defines `api-runtime` on port 4174 and `nginx-runtime` on port 8080. Both targets include health checks.
- `nginx/default.conf` proxies API paths to `http://app:4174`, and applies a
  10 requests/second per-client zone with route-specific burst limits.
- `server/github-proxy.ts` maintains an in-memory cache per API process. No
  shared cache or globally shared rate-limit state is in scope.
- The existing API supports an optional `GITHUB_TOKEN` and an external
  `VLLM_API_URL`; the CDK stack must not contain secret values. Chat inference
  requires a separately supplied external vLLM endpoint.
- `.dockerignore` excludes dependency directories, virtual environments, local
  environment files, and common secrets. Add `backend/cdk/cdk.out/` to the
  ignore list before CDK output can enter Docker build contexts.
- Node.js `v22.23.5` and npm `10.9.9` are available locally; Docker CLI is
  present. AWS CDK CLI and AWS CLI are not available on PATH, and no AWS
  credentials or deployment authorization were provided.
- `backend/cdk/`, `backend/app/`, and `frontend/` are currently empty. The
  existing `backend/.venv/` is generated/ignored and does not indicate a Python
  application backend.

## Tech stack

- TypeScript and AWS CDK v2 (`aws-cdk-lib`, `constructs`).
- A project-local `aws-cdk` CLI in `backend/cdk/`; no global installation.
- Existing root Dockerfile targets packaged as CDK Docker image assets.
- CDK fine-grained CloudFormation assertions for infrastructure tests.
- Node.js 22, matching project CI and Docker.

## Project structure

```text
frontend/
  README.md                 # Points to the authoritative root src/ app
backend/
  app/
    README.md               # Points to the authoritative root server/ API
  cdk/
    package.json
    package-lock.json
    cdk.json
    bin/
    lib/
    test/
src/                         # Existing frontend; unchanged location
server/                      # Existing API; unchanged location
Dockerfile                   # Existing api-runtime/nginx-runtime targets
```

The CDK package must remain isolated from the frontend's root dependencies.
Container assets use the repository root as the build context, the existing
Dockerfile, and explicit target selection. Keep generated CDK output and nested
dependency directories out of that context. Set `VITE_BASE=/` for the
ALB-hosted root path; the checked-in portfolio config otherwise targets the
GitHub Pages `/gitprofile/` path.

## Infrastructure requirements

- Create an ECS cluster and two Fargate services: API and Nginx.
- Expose only Nginx through the ALB. Configure the target container/port as
  `nginx-runtime:8080` and preserve its health check.
- Build the frontend image with `VITE_BASE=/` and
  `VITE_GITHUB_API_PROXY=true` so assets use the ALB root path and API requests
  continue through Nginx.
- Expose the API only to Nginx over the internal service-discovery name
  `app:4174`; do not create a public API listener or public API ingress rule.
  The task may have a public-subnet address, but its security group must deny
  direct internet ingress.
- Use one desired task per service in V1. Do not enable autoscaling; document
  that API cache and Nginx limit state are per task.
- Use public subnets for the preview without a NAT gateway. Apply security
  groups so Nginx ingress is ALB-only and API ingress is frontend-only.
- Ensure ALB-forwarded client addresses are used for Nginx's existing per-IP
  rate-limit key. Trust forwarded headers only from the ALB's network path and
  restrict Nginx ingress to the ALB security group; do not trust arbitrary
  client-supplied `X-Forwarded-For` values. Verify that the selected Nginx
  image includes `ngx_http_realip_module`; if not, stop and resolve the
  configuration approach rather than silently using an untrusted header.
- Make task sizing and AWS account/region deployment-time inputs rather than
  embedding account-specific values in source.
- Do not add a production HTTPS listener without a configured domain and
  certificate. The V1 HTTP listener is for temporary preview only.

## Commands

The CDK package should document and provide local commands equivalent to:

```sh
npm --prefix backend/cdk ci
npm --prefix backend/cdk test
npm --prefix backend/cdk run synth
```

Synthesis and unit tests must not require AWS credentials or context lookups.
Future bootstrap/deployment commands may be documented, but must be clearly
marked as AWS-mutating operations requiring explicit authorization.

## Code style

- Follow the repository's TypeScript, formatting, and naming conventions.
- Keep CDK constructs small and readable; use CDK v2 APIs and explicit
  resource/service names where they clarify the deployment.
- Keep secrets out of source, context files, examples, logs, and synthesized
  configuration.
- Keep public ingress narrow and use security-group references rather than
  broad task ingress rules.
- Add comments only for non-obvious deployment constraints, especially the
  trusted-proxy/rate-limit behavior and preview-only HTTP setting.

## Testing strategy

- Use `aws-cdk-lib/assertions` fine-grained assertions for the synthesized
  CloudFormation template; do not rely solely on snapshots.
- Assert the ALB targets Nginx on 8080, API ingress on 4174 is restricted to
  Nginx, the `app:4174` service-discovery contract is present, task ingress is
  restricted, and the preview listener is HTTP-only.
- Test that the generated Nginx configuration preserves per-client rate
  limiting behind the ALB without trusting arbitrary forwarded headers.
- Verify the built frontend uses `/` as its public base path and routes API
  requests through the Nginx proxy.
- Run `npm --prefix backend/cdk test` and `npm --prefix backend/cdk run synth`
  without AWS credentials.
- Build both existing Docker targets locally when the Docker engine is
  available.
- Run the repository's `npm run lint`, `npm run prettier`, `npm run build`,
  `npm run test:unit`, and `npm run test:e2e` after implementation; report any
  unavailable tools or blocked checks.
- Do not run deployment or bootstrap as a test.

## Boundaries

- **Always:** preserve root `src/` and `server/` as source of truth; retain the
  Nginx-to-API route contract; restrict task ingress; document the preview's
  HTTP-only status and per-task state.
- **Ask first:** deploy or bootstrap AWS; add a custom domain/certificate;
  introduce shared cache, token/secret provisioning, autoscaling, or vLLM
  infrastructure; alter the existing application architecture.
- **Never:** commit credentials, create AWS resources without authorization,
  move/duplicate application source, expose the API publicly, or represent the
  HTTP preview as production-ready.

## Success criteria

- The empty integration directories gain concise documentation that points to
  the existing application source rather than duplicating it.
- The isolated TypeScript CDK app synthesizes offline and has focused
  CloudFormation assertions.
- The synthesized topology is ALB -> Nginx -> internally reachable API, with
  the established `app:4174` contract and restricted security groups; the API
  has no public ingress even though preview tasks use public subnets.
- The existing per-client Nginx rate limit remains keyed to the real client
  address after ALB forwarding, and rate-limit/cache state is explicitly
  documented as per task.
- The frontend image is built for the ALB root path rather than the GitHub
  Pages project subpath.
- V1 preview uses HTTP and is explicitly not production-ready; no deployment,
  bootstrap, credentials, or live AWS resource changes occur.
- Docker build contexts exclude generated CDK output and local secrets.

## Out of scope

- Live AWS deployment, account bootstrap, credential setup, or resource
  creation.
- Production DNS/TLS configuration, WAF, CDN, or custom-domain migration.
- Terraform, relocation of app source, a Python backend, or changes to the
  GitHub Pages deployment.
- Shared/distributed cache or rate limiting, token-management services, and
  GPU/model hosting.

## Open questions for implementation planning

- Which AWS region and Fargate CPU/memory sizing should be used at deployment?
- How should optional `GITHUB_TOKEN` and external `VLLM_API_URL` values be
  supplied at runtime without committing secrets?
- What domain and TLS certificate will be used before any production exposure?
- What budget and availability target should govern task count and future
  scaling?

## Sources

- AWS CDK bootstrapping: <https://docs.aws.amazon.com/cdk/v2/guide/bootstrapping.html>
- AWS CDK testing and fine-grained assertions:
  <https://docs.aws.amazon.com/cdk/v2/guide/testing.html>
- `ApplicationLoadBalancedFargateService` API:
  <https://docs.aws.amazon.com/cdk/api/v2/docs/aws-cdk-lib.aws_ecs_patterns.ApplicationLoadBalancedFargateService.html>
- Docker image assets and Docker target selection:
  <https://docs.aws.amazon.com/cdk/api/v2/docs/aws-cdk-lib.aws_ecr_assets.DockerImageAsset.html>
- ECS Service Connect:
  <https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-connect.html>
- ALB forwarded headers and trust considerations:
  <https://docs.aws.amazon.com/elasticloadbalancing/latest/application/x-forwarded-headers.html>
- Nginx real client IP module:
  <https://nginx.org/en/docs/http/ngx_http_realip_module.html>
- Nginx request-rate limiting:
  <https://nginx.org/en/docs/http/ngx_http_limit_req_module.html>
- Vite public base path:
  <https://vite.dev/config/shared-options.html#base>
