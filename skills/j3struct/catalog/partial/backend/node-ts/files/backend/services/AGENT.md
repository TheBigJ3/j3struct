# Rules
- `services/` is where functionality lives: both what an `api/` route calls and what an `mq/` job calls. Route and job files stay thin (validate, call a service, shape the result); the DB, queue and business logic goes here.
- Organize by system: one folder per system inside its tier, e.g. `services/<tier>/accounts/`. That folder name is the system's name and is how it finds its types: it mirrors `types/native/<system>` and `types/zod/<system>` (`types/AGENT.md`). No name or id is declared anywhere else; the path is the link.
- One file = one thing the system acts on, holding every operation on it, named `<thing>Methods.ts`: `heldTicketMethods.ts` owns creating a hold, releasing it, attaching a checkout session to it and claiming it for fulfillment. Split a system by what's being acted on, not by action: a second file appears when a second thing does (`ticketEntryMethods.ts` beside `heldTicketMethods.ts`), never because one thing accumulated too many verbs. The one companion file is `<thing>Checks.ts` for that thing's pure checks.
- Grouping that way is what lets the shared, unexported helper exist: `heldTicketRestockAndRelease` is private to `heldTicketMethods.ts` and reused by three of its exports, because everything that can restock a hold lives in that one file. Spread across three files, the helper would have to be exported, which makes an internal step look like part of the system's surface.
- The file name doesn't shorten the function names inside it: `heldTicketMethods.ts` still exports `heldTicketCreateWithTicketCart`, not `createWithTicketCart`, so the name carries on its own in a stack trace or an import list.
- No global types here. A type or zod schema needed by more than this one file goes in `backend/types`, or `shared/src/types` if it crosses the API, and is imported back. One used only within its own file stays inline.

# Code style
The backend follows "functional core, imperative shell".

- `<thing>Checks.ts` files are the functional core: pure functions that take rows or values and return values or throw, with no I/O.
- `<thing>Methods.ts` files are the shell: functions grouped by the thing they act on, doing the DB, Redis and external work.
- Why: unique function names keep search and jump-to-definition exact for people and agents, and the entry point keeps owning its query plan (see Data access).

# Tiers
Services are split into tiers, and imports only go one way, each tier importing only the tiers before it. Lint enforces this.

{{FULL: the tiers in import order, as a table of tier and the systems it holds, e.g. TicketBase: "`platform/` (users, sessions, organizations, roles, projects, apiKeys, billing) → `core/` (storage, cache, idempotency, jobRequests, health) → `events/` (events, ticketTypes, checkout, orders, tickets, refunds) → `addons/` (features that switch on per plan)"}}

A new system goes in the lowest tier that doesn't need to import upward.

# Specifics
- A service function receives plain, already-validated arguments; the caller (`api/` handler or `mq/` job) validates with zod first. A service defines its own zod schema only for an internal shape the caller doesn't provide, kept local unless a second caller needs it.
- Service signatures are free of `req`/`res` and queue or job objects: take the fields needed and return plain data, so the same service is called from a route and a job without adapting it.
- Import the database, cache, queue and external clients from `loaders/` singletons; never instantiate a client or pool inline (`loaders/AGENT.md`).
- On a domain failure (not found, invalid state), throw a `UserError` from the system's catalog rather than returning an error shape, so it formats the same whether the caller is a route or a job.
- Audit logging for sensitive changes stays out of services; the caller logs it after the service call succeeds (`api/AGENT.md`).
- Job-triggered functionality lives in the same file as its route-triggered counterpart when they act on the same thing (`orderCreate` and `orderExpire` both in `orderMethods.ts`): group by what's acted on, not by which layer calls it.
- Permission checks that depend on the data (a member acting on a record outside their scope) are pure checks in `<thing>Checks.ts`, given the actor and the row.
{{APPEND tenancy}}

# Data access
Latency is set by how many sequential trips a request makes to Postgres, Redis and external APIs, not by how many files the code spans: every `await` on one of them is a network round trip, and the pool is shared by every request in flight.

- The function a route or job calls is the entry point, and it owns the request's query plan: it decides every trip and keeps them within the budget in `backend/Scaling.md`, "Round trips".
- What an entry point calls is either another export of its own system's file, or a pure function that takes rows and returns values or throws: `ticketCheckEventOpen(event)` checks the event it's handed rather than fetching one.
- A read one flow needs across systems (the buyer, the event and its tiers for checkout) is a private function in the file of the thing the flow acts on, joining the other systems' tables directly, not assembled from each system's exported getter.
- An exported getter that runs its own query (`userGetEmail`) is for callers that need only that. Never chain several of them in one request.
- Independent reads on Postgres go in one statement (join, subquery, `EXISTS`), not `Promise.all`: every query in a `Promise.all` holds its own pool connection, so it buys latency with capacity. `Promise.all` is for reads across different backends.
- Filter, sort and shape in SQL. Don't load a relation tree and `.filter()` it in JS, and let a polling endpoint select only the columns it answers with.
- Several Redis commands in a row go in one pipeline, `MULTI`, or Lua script. A Lua script's cost stays flat or grows with what it changes, never with every member of a set.
- In raw `sql`, pass a list as `${sql.param(ids)}::text[]` and match it with `= any(...)`. A bare array is expanded into a row (`($1, $2)`), which Postgres can't cast to an array.
- Prefer a single statement (`UPDATE … RETURNING`, a CTE that inserts, `ON CONFLICT`) to a transaction: a transaction adds `BEGIN`/`COMMIT` trips and holds its locks across the network. Use one only when JS must decide between statements, and never call an external API, Redis or a queue inside it.
- Helpers that write take a `DbExecutor` so a caller can fold them into its own statement or transaction instead of paying a separate trip.
- Data that rarely changes may be cached through the cache system's `cacheMethods.ts`. A cache declares itself with `cacheDefine` in the file that reads it; there is no central list of caches, and adding one never means registering it anywhere else.
- Every service that writes data a cache holds calls `cacheBust` with that entry's `key` after the write commits, in the same function as the write.
- A cached value is the JSON-safe shape the route returns (dates as ISO strings). Bump the cache's `shape` whenever that shape changes, so a deploy never serves an entry the old code wrote. A collection is cached only when the whole of it is small enough to filter per request in JS, since a request's own parameters (a timestamp, a page) never become part of the key.
- What must be exact when it's read is never cached: {{FULL: the project's never-cached data, e.g. "stock, holds, orders, order status, transfers, sessions, user flags and anything checkout reads"}}. A page that shows one of them caches everything else and reads that part fresh on top.
- An external call the user doesn't need the answer to right now (reconciling with an external service, sending an email, delivering a webhook) goes to an `mq/` job, not the request path.
