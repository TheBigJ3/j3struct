
# RequestContext

- Every service function that touches tenant data takes a `RequestContext` as its **first argument**: {{FULL: its fields, e.g. TicketBase: "`{ environmentId, projectId, organizationId, livemode, plan, isOwner, permissions, actor, db }`"}}.
  - `db` is a `DbExecutor` (the pool or a transaction) with the tenant already set for row-level security.
  - `actor` says who is acting: a user, a key, or the system (jobs).
- The caller builds it, never the service: the auth middleware for routes (`api/AGENT.md`), the job for `mq/` (`mq/AGENT.md`).
- The database handle for tenant data is always the context's `db`. Platform services may use the loader's `db` directly.
- A caller that needs several writes in one transaction passes a context whose `db` is the transaction, so the services' writes join it.
- Platform-only functions (login, account setup, staff tools) take plain arguments or a context without a tenant. They never fake a tenant id.
- Services never read the tenant from anywhere else: no env, no globals, no module state. The context is what makes forgetting the tenant impossible.
