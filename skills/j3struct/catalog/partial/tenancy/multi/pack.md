---
factor: tenancy
choice: multi
picked-when: Many tenants (organizers, clubs, customers' accounts) share one backend and one database
requires: [backend/node-ts]
excludes: [tenancy/single]
sources: [LateNight-Stelta backend/AGENT.md "Organizer-agnostic" and "Multi-tenant data", backend/Scaling.md, backend/services, mq, schemas, api, middleware and types AGENT.md, SteltaBrain backend/AGENT.md "Multi-tenant data" and ONBOARDING.md]
---

One shared backend and one shared Postgres for every tenant, separated by the tenant id and row-level security, with the tenant passed explicitly as a `RequestContext` so no code can forget it. TicketBase built it; SteltaBrain wrote the same rules as its target ("one shared Postgres, `organizer_id` first in indexes, row-level security") with `dbFor(organizerId)` where TicketBase has the context's `db`. The rules use the word "tenant"; the slot in `backend/AGENT.md` names what a tenant is in this project and its id column. Everything here is text placed into `backend/node-ts` files through `{{APPEND tenancy}}` (`catalog-format.md`, "Fragments into pack files"), because multi-tenancy runs through every backend folder and the backend pack must read right without it.

## Adds

- `append/backend/AGENT.md/tenancy.md`: per-tenant values from the database, adding a tenant never needs a deploy, and the "Multi-tenant data" section.
- `append/backend/Scaling.md/tenancy.md`: "Many tenants on one system".
- `append/backend/api/AGENT.md/tenancy.md`: handlers act on `context.tenant` and pass it to services.
- `append/backend/middleware/AGENT.md/tenancy.md`: `identify` returns the tenant it checked against.
- `append/backend/services/AGENT.md/tenancy.md`: the `RequestContext` section.
- `append/backend/mq/AGENT.md/tenancy.md`: jobs carry the tenant id; queues are fair per tenant.
- `append/backend/types/AGENT.md/tenancy.md`: where `RequestContext` lives.
- `append/backend/schemas/AGENT.md/tenancy.md`: tenant id column, row-level security, grants, composite foreign keys, platform tables.

## Full-dynamic slots

- `backend/AGENT.md` → what differs per tenant (sender name, domains, fee, Stripe account); what a tenant is and its id column (TicketBase: an environment, `environment_id`; SteltaBrain: an organizer, `organizer_id`); the tenancy decision doc (`Docs/initial/03-tenancy-and-accounts.md`).
- `backend/Scaling.md` → the trip budget for a handler on tenant data (3: opening the tenant transaction, then 2 statements).
- `backend/api/AGENT.md` → how the tenant transaction opens and commits around a handler (`routeRespond`, `afterCommit`).
- `backend/middleware/AGENT.md` → how a request names its tenant (the key's environment, or the `TicketBase-Environment` header).
- `backend/services/AGENT.md` → the `RequestContext` fields.
- `backend/mq/AGENT.md` → how per-tenant queue fairness is built (`fairPerEnvironmentPerSecond`).
- `backend/schemas/AGENT.md` → the drizzle tenant column, the setting the policy reads, the tenant role (`ticketbase_tenant`), the platform tables.

## Choices not taken

- A database per tenant: N migrations, too many connections, no cross-tenant queries (SteltaBrain's rejected option). The no-cross-tenant-foreign-keys rule keeps moving one big tenant to its own database possible.
- `dbFor(tenantId)` as the way to a handle (SteltaBrain): replaced by the context's `db`, already inside the tenant's transaction.
- Multi-tenant rules written as a target and built later ("once Stelta has 3+ clients", SteltaBrain): a project in that state picks `tenancy/single` and fills its "others may share this backend later" slot, then switches packs when the build starts.
- ClickHouse tenancy (`environment_id` first in `ORDER BY`, row policies, `clickhouseQuery` refusing SQL without the tenant parameter) and metrics with the tenant id as first dim: they belong with an `analytics/clickhouse` pack, which would leave its own `{{APPEND tenancy}}` marker for this pack to fill.
- Organization-scoped composite foreign keys and permission `LEVEL`s (TicketBase): part of TicketBase's account model, not of tenancy itself.
