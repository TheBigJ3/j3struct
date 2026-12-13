---
factor: backend
choice: node-ts
picked-when: The project has a backend, written in TypeScript on Node
requires: [language/typescript, platform/web-monorepo]
excludes: []
sources: [LateNight-Stelta backend/ and shared/AGENT.md, SteltaBrain Platform backend/ and ONBOARDING.md, AdventureWorld backend/CLAUDE.md files]
---

A modular monolith on Node: one codebase, one Docker image, one entry point per process type, every container safe to kill. The folder rules (`api/`, `services/`, `mq/`, `loaders/`, `modules/`, `types/`, `schemas/`, `tests/`) held nearly word for word across Adventure World, SteltaBrain and TicketBase; LateNight-Stelta's newest wording is used where they differ (`UserError` over `AppError`, catalogs in `shared/`, `middleware/` with self-registering auth kinds, no comments at all). Self-registration ("No running lists") and "Finding the source" are the spine: every part of a feature is found from its name, and adding one never means editing a list. One tenancy choice (`tenancy/single` or `tenancy/multi`) must be picked with it; both fill the `{{APPEND tenancy}}` markers these files leave.

## Adds

- `backend/AGENT.md`: no running lists, finding the source, logging, processes and many containers, code style, brand-neutral, env and secrets, entry points.
- `backend/ProgrammingStyle.md`: carries `language/typescript`'s `rules.md`, then the backend's errors, error and permission catalogs, and messages written for agents.
- `backend/Scaling.md`: round trips, pagination, atomic writes, jobs, indexes, migrations, limits, realtime, caching, what Redis may hold, load tests.
- `backend/api/`, `middleware/`, `services/`, `mq/`, `loaders/`, `modules/`, `types/`, `schemas/`, `tests/` `AGENT.md`: one per folder with rules of its own.
- `shared/AGENT.md`: the shared types contract, additive-only inside `v1`.
- Root `50-stack`: the backend stack seed. Root `70-team`: schema, migration and contract changes are opt-in.
- `{{APPEND tenancy}}` markers in `backend/AGENT.md`, `Scaling.md`, `api/`, `middleware/`, `services/`, `mq/`, `types/` and `schemas/` `AGENT.md`.

## Full-dynamic slots

- `backend/AGENT.md` → further folders with an `AGENT.md`; further self-registering kinds (TicketBase: MetricHouse metrics); laptop-only logging exceptions (`EMAIL_TRANSPORT=log`); the process types (`api`, `worker`); what runs the containers (ECS tasks); live-update channel scopes; the secret store path (`/ticketbase/{local,staging,prod}/backend/<KEY>`).
- `backend/ProgrammingStyle.md` → the API-responses decision doc; further permission fields (`LEVEL`, `SENSITIVE`). The "Permission catalogs" section and its row in `backend/AGENT.md` are deleted when the project has no permissions (guidance block).
- `backend/Scaling.md` → smallest real load and peak; how the trip budget is measured (`postgresTrips`, `TRIP_BUDGET_STRICT`); growing and capped lists; exceptions to "no external calls in a transaction" (the Stripe PaymentIntent); the money source of truth (Stripe); the live-update transport (SSE over Redis pub/sub); other durable stores (ClickHouse with S3 archive); hot paths and the load-test tool (Murmur).
- `backend/api/AGENT.md` → the surfaces (Project, Management, staff, hooks); who may call what ("no private routes for our own dashboard"); further `defineRoute` fields (`appOnly`, `extendsSession`); the auth kinds.
- `backend/middleware/AGENT.md` → which routes other sites may read (`corsSite`, `settings.site.origins`).
- `backend/services/AGENT.md` → the tiers (`platform/` → `core/` → `events/` → `addons/`); never-cached data.
- `backend/mq/AGENT.md` → how a job reports back (job requests).
- `backend/modules/AGENT.md` → id prefixes.
- `shared/AGENT.md` → what's generated from it (OpenAPI, SDK); further shape families (webhook payloads).
- Root `50-stack` → Node version, Postgres host, extra services, extra Compose services.

## Choices not taken

- `clickhouse/AGENT.md` and `metrics/AGENT.md`: tied to ClickHouse and MetricHouse, which only TicketBase and SteltaBrain run. A later `analytics/clickhouse` pack can add them (migrations as one statement per file, `environment_id` first in `ORDER BY` with row policies, `ReplacingMergeTree` for metric tables, bounded dims), filling `{{APPEND tenancy}}` from `tenancy/multi` the same way.
- `sockets/` with socket.io and a Redis adapter (Adventure World, SteltaBrain): replaced by Server-Sent Events over Valkey pub/sub in TicketBase. A `realtime/socketio` choice could bring it back.
- `data/` for generated static reference files (Adventure World, SteltaBrain): too rare to seed; add per project.
- One process with two pools routed by `jobScope` (Adventure World): replaced by a pool per process type.
- `index.ts` as the one entry point with `dotenv/config` (Adventure World, SteltaBrain): replaced by one entry point per process type and Node's `--env-file-if-exists`.
- Route files exporting `{ config, handler }` with `authRequired`/`authRole` (Adventure World, SteltaBrain): replaced by `defineRoute` with named auth kinds and permission catalogs.
- `infra/AGENT.md`: belongs to the platform's hosting, not the backend; `platform/web-monorepo` owns it.
- Other ORMs, queues, HTTP frameworks or loggers: the stack is fixed; a different one is a sibling choice (`backend/<name>`).
