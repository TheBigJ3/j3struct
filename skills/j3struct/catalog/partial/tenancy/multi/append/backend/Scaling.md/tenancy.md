
# Many tenants on one system

- Every query on tenant data filters by the tenant id. Row-level security is the backstop, not the plan.
- The database handle comes from the `RequestContext`, which has the tenant set on its session. NEVER import a global db handle for tenant data.
- The tenant id goes first in every composite index on tenant tables.
- Cache keys, rate-limit keys, pub/sub channels, storage paths, queue payloads and log lines all include the tenant.
- NEVER join tenant tables to platform tables in a tenant query.
- Rate limits and queue fairness are per tenant, so one tenant's peak can't starve the others.
- {{FULL: the trip budget for a handler on tenant data, e.g. TicketBase: "A handler on organizer data gets 3 trips: the one that opens the tenant transaction and sets the environment, then 2 statements"}}
