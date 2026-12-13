`infra/` is all of {{PROJECT}}'s {{FULL: cloud, e.g. "AWS"}} infrastructure, in CDK with TypeScript. Why it's shaped this way: `Docs/initial/{{FULL: NN}}-infrastructure.md`.

# Rules
- Nothing is created by hand in the cloud console, except the first account and organization setup. If it exists in the cloud, it's in CDK.
- One stack per concern: {{FULL: the stacks, e.g. "network, data (Valkey), compute (ECS cluster, `api` and `worker` services, ALB), email (SES), secrets (Parameter Store paths), CI access (GitHub OIDC role)"}}. Stacks pass references through props, never by hard-coded name or ARN.
- Every stack is deployed to `staging` and `prod`, in separate accounts, from the same code. Differences between them (sizes, Multi-AZ, retention) live in one typed config per stage, never in `if (stage === "prod")` scattered through stacks.
- Stateful resources (databases, caches, any bucket) have deletion protection and `RemovalPolicy.RETAIN` in prod.
- Smallest sizes that work, with autoscaling. {{FULL: what each service scales on, e.g. "`api` scales on CPU and request count; `worker` scales on queue depth"}}.
- Secrets are never in CDK code or CloudFormation output. CDK creates the Parameter Store path; the value is set once out of band.
- Every resource is tagged with `stage` and `service` so cost per service can be seen.
{{IF backend/node-ts}}- Database migrations run as a one-off task in the deploy pipeline, before the new {{FULL: the backend's process types, e.g. "`api` and `worker`"}} tasks start.
- The load balancer accepts traffic only from the CDN's IP ranges, and the API's `TRUST_PROXY` is the number of proxies in front of it (the CDN and the load balancer: 2). Otherwise the per-address rate limits either lump every client into the CDN's addresses or can be skipped with a forged `X-Forwarded-For`.
{{END}}- A paid service outside the cloud account (managed Postgres, say) stays outside CDK. Its connection strings are set once in Parameter Store, like any secret, and a new project or branch there is created only with {{OWNER}}'s go-ahead.
- {{FULL: what infra/ deliberately doesn't manage, and where that is decided, e.g. "Cloudflare resources (DNS, Workers, KV, R2, Cloudflare for SaaS) are not managed here. Changing how they're managed is a decision for `Docs/decisions/`." Drop the line if CDK manages everything}}
- A change here is a big change (root `AGENT.md`). Run `cdk diff` against staging and include the result in the PR.
