- Per-tenant values ({{FULL: what differs per tenant, e.g. "sender name, domains, fee, Stripe account"}}) come from the database, never from code or env.
- Adding a tenant never needs a deploy.

# Multi-tenant data

Every tenant shares one backend and one Postgres, separated by the tenant id and row-level security. The tenant is {{FULL: what one tenant is and its id column, e.g. TicketBase: "an environment, a project's sandbox or live side (`environment_id`)"; SteltaBrain: "an organizer (`organizer_id`)"}}. Why: {{FULL: the tenancy decision doc, e.g. "`Docs/initial/03-tenancy-and-accounts.md`"}}.

- Every table holding tenant data has the tenant id, first in its indexes, with row-level security (`schemas/AGENT.md`).
- Services get their database handle from the `RequestContext` (`services/AGENT.md`).
- Every job on tenant data carries the tenant id (`mq/AGENT.md`).
- Queries on tenant data never join platform tables.
- No foreign keys across tenants, so one tenant can later move to its own database.
- A log line about tenant data carries its tenant id.
- Per-tenant settings live in the database, never in env.
