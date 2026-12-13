---
factor: tenancy
choice: single
picked-when: The backend serves one tenant: one business's data, even if more may come later
requires: [backend/node-ts]
excludes: [tenancy/multi]
sources: [AdventureWorld backend/CLAUDE.md "Client-agnostic" and services/CLAUDE.md, SteltaBrain AGENT.md (multi-tenant rules as a target, built later)]
---

One tenant, so no tenant id, no tenant context and no row-level security: services take plain arguments and import the loader's `db`, as Adventure World's did. The brand still stays out of code; that rule held in all three source projects, single-tenant Adventure World included, and lives in `backend/node-ts`'s "Brand-neutral" section. This pack adds only where the brand details come from and says what isn't there, through `{{APPEND tenancy}}` in `backend/AGENT.md` (`catalog-format.md`, "Fragments into pack files"). Every other `{{APPEND tenancy}}` marker is removed.

## Adds

- `append/backend/AGENT.md/tenancy.md`: brand details from env or stored data, and the "Single tenant" section.

## Full-dynamic slots

- `backend/AGENT.md` → who the backend serves (the organizer, Adventure World); whether others may share it later and what that keeps out of code (Adventure World: "planned to serve future clients").

## Choices not taken

- Writing `tenancy/multi`'s rules in now as a target, built later (SteltaBrain): a project expecting more tenants says so in the slot instead, and switches to `tenancy/multi` when the build starts.
