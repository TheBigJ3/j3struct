# Scaling rules

Every rule here exists because breaking it works fine for {{FULL: the smallest real load, e.g. "one organizer with 4 events a year"}} and fails when {{FULL: the peak the system is built for, e.g. "hundreds of organizers share the system and several drop tickets at once"}}. "Works on my machine" is not evidence. MUST/NEVER rules are not optional; guides say when to choose what.

# Round trips

- A request's latency is its sequential trips to Postgres, Redis and external APIs. In-region a trip is ~1–5 ms; from a laptop ~46 ms.
- **Aim for one Postgres statement per request handler.** Design the query for the whole request first, then the code around it.
- **Budget per entry point, not counting middleware:** a read ≤ 2 sequential trips, a write ≤ 3, counting `BEGIN` and `COMMIT`. All middleware together makes at most 1.
- {{FULL: how the budget is held and measured, with any named additions, e.g. TicketBase: "Every request counts its own trips; the request log line carries `postgresTrips: { middleware, handler }`. Over budget, production logs `trip_budget_exceeded`; with `TRIP_BUDGET_STRICT=true` (local, tests, staging) the request fails with a `ServerError`. A POST sent with an `Idempotency-Key` gets 2 more trips"}}
- A second trip is justified only when it depends on the first's result and can't be one statement: e.g. a Redis check that decides whether to write to Postgres, or a read that must happen before an external call.
- **Group by writing SQL that does the whole job:** one `SELECT` with joins or subqueries for everything a page shows; `UPDATE … FROM` or `INSERT … SELECT` for a write that depends on other rows; a CTE (`WITH … UPDATE … RETURNING`) when a write and the read after it belong together; `EXISTS` for a check before a write, inside the write's `WHERE`.
- **Never call two functions that each run their own query in one request.** A service's exported getter is for a caller that needs only that. A flow that needs data from several systems gets one private query in the file of the thing it acts on (`services/AGENT.md`, "Data access").
- A helper that writes takes a `DbExecutor` so its statement joins the caller's statement or transaction instead of costing its own trip.
- Independent reads on Postgres go in one statement (join, subquery, `EXISTS`). `Promise.all` is only for different backends (Postgres + Redis + an external API).
- NEVER run a query inside a loop (N+1). Use a join, or one query with `= ANY($ids)`.
- NEVER `await` Redis in a loop. Use a pipeline, `MULTI`, or a Lua script.

# Lists and pagination

- Paginate any list whose size grows with usage: {{FULL: the project's growing lists, e.g. "orders, tickets, users, visitors, transfers, audit logs"}}.
- A list may be unpaginated only if its size has a small fixed ceiling in the product: {{FULL: examples, e.g. "ticket tiers of one event, staff of one event"}}. When unsure, paginate.
- Use keyset pagination: `WHERE (created_at, id) < ($cursor) ORDER BY created_at DESC, id DESC LIMIT $n`. Default 50, max 100. The response carries `nextCursor`.
- `OFFSET` only for admin tables that also have filters, and never past page 20.
- NEVER return "all rows" from an endpoint. Exports (CSV, full lists) are jobs: build the file in the background, put it in object storage, send a signed link.
- NEVER compute totals, charts or stats from a full list on the client. Aggregates are computed in SQL and served by a summary endpoint. Each number has one definition, in one query, used everywhere it's shown.

# Atomic, safe and fast writes

- Prefer one conditional statement to read-then-write. Stock: `UPDATE … SET remaining = remaining - $n WHERE id = $id AND remaining >= $n RETURNING`. Zero rows returned means sold out. NEVER `SELECT` the stock, check it in JS, then `UPDATE`.
- State changes are compare-and-set: `UPDATE orders SET status = 'paid' WHERE order_id = $1 AND status = 'pending' RETURNING`. Zero rows means someone else already moved it, so do nothing.
- Uniqueness is enforced by constraints plus `ON CONFLICT`, never by checking first.
- Every write triggered from outside is idempotent and stores its key under a unique constraint: webhooks by the sender's event id, retryable requests by a client-generated request id, jobs by job id. A replay returns the first result.
- Use a transaction only when JS must choose between statements. Keep it short, lock only the rows you change (`FOR UPDATE`), always lock in the same order (parent before child), and NEVER call an external API, Redis or a queue inside one.
- {{FULL: named exceptions to "no external calls inside a transaction", each with its decision doc, e.g. TicketBase: "checkout creates its Stripe PaymentIntent after the transaction's read and before its write, while no row is locked"; drop the line when there is none}}
- Enqueue jobs and send emails after the commit, never before. If the enqueue fails after the commit, a reconciler (a sweep that finds unfinished work) must be able to find and finish it. Every multi-step money flow needs a reconciler.
- Money is integer cents. {{FULL: the source of truth for money, e.g. "Stripe is the source of truth; our rows are a cache Stripe can correct"}}
- Multi-key Redis changes that must happen together go in one Lua script or `MULTI`.

# Jobs (BullMQ)

- Every job can run twice (at-least-once delivery). Running it twice must be harmless: start with a compare-and-set or a state check, and exit as a no-op if the work is already done.
- Payload = ids only. NEVER pass full rows; the job re-reads current state.
- Deterministic `jobId` for anything that should exist once, e.g. `releaseOrder:<orderId>`, so double-enqueues collapse.
- Bounded retries with exponential backoff. A job that exhausts its retries raises an alert. It never fails silently.
- NEVER process an unbounded set in one job. Work in batches of ≤ 500 rows and re-enqueue a follow-up job with a cursor.
- Sweeps and crons use indexed queries with `LIMIT`. NEVER scan a whole table.
- Each queue sets its concurrency below the rate limit of the external API it calls.
- A job must finish well inside its lock duration. Split long work rather than extending locks.
- Anything the user doesn't need right now (emails, texts, reconciling with an external service, exports, analytics) is a job, not part of the request.
{{APPEND tenancy}}

# Indexes and queries

- Every `WHERE` and `ORDER BY` on a request path has a supporting index. Every foreign key column is indexed.
- Any new query on a table expected to pass 10k rows gets an `EXPLAIN ANALYZE` in the PR. No sequential scans on hot paths.
- NEVER wrap an indexed column in a function in `WHERE` (`lower(email) = …`) unless an expression index exists for it.
- NEVER use `LIKE '%term%'` on large tables. Use a trigram index or a search column.
- Select only the columns the response needs.

# Migrations

- Changes are expand/contract: add the new thing, deploy code that writes both, backfill, switch reads, then remove the old thing in a later deploy. NEVER rename or drop in the same deploy as the code change.
- Indexes on existing tables are created with `CREATE INDEX CONCURRENTLY IF NOT EXISTS`, one per file in `migrations/concurrent/` (`NNNN_short_description.sql`). Drizzle runs its migrations in one transaction, where `CONCURRENTLY` can't run, so `npm run db:migrate` runs these afterwards, outside a transaction, and records them. Declare the index in the schema too and run `db:generate`, then move the generated `CREATE INDEX` into a concurrent file, so the snapshot knows it exists.
- Migrations set `lock_timeout`. A migration that would lock a hot table for more than a second gets redesigned.
- Backfills run as batched jobs, not inside the migration.
- Schema changes ship as generated migration files reviewed in the PR. `db:push` is for personal dev databases only.

# Timeouts and limits

- The API's Postgres pool sets `statement_timeout` (5 s). The job pool may allow more.
- Every external call has a timeout and a bounded retry.
- Request bodies are size-limited. Responses are bounded by pagination.
- Public API limits are enforced, not assumed: request body size, items per request, results per page.
- Every public route has `rateLimitPoints`. Expensive routes cost more points.

# Realtime and analytics

- Live updates go out over {{FULL: the transport, e.g. "Server-Sent Events fed by Redis pub/sub"}}, on channels scoped to who may see them, never broadcast to everyone.
- Any container or job publishes; it never needs to know which container holds the listener's stream.
- Publish after the commit, never inside a transaction. Payloads are signals (type and ids), never rows; the client refetches. Bulk operations emit one summary event. Throttle to about 1 per second per channel.
- Analytics are summary queries with supporting indexes, or rollup tables updated by jobs. Never computed in a client-facing request.

# Caching

- Follow the cache rules in `services/AGENT.md`, "Data access".

# What Redis may hold

Redis can be wiped at any time: a failover loses the last writes, and a bad deploy or a flush loses everything.

- Redis holds only:
  - caches that can be rebuilt from Postgres;
  - short-lived coordination whose loss has a written worst case: holds, locks, rate limits, in-flight claims;
  - messages in transit that a Postgres row and a reconciler stand behind: BullMQ jobs, pub/sub.
- NEVER the only copy of something that happened or must last: sessions, "already sent" records, ids, attribution, notifications, anything about money. Those are Postgres rows{{FULL: any other durable store, e.g. ", or ClickHouse with its S3 archive for analytics"; nothing when there is none}}.
- Ids are random, never a Redis `INCR`.
- Test every new key: "If Redis were wiped now, what's lost?" The answer is "nothing that can't be rebuilt", or a worst case written in a decision doc.

# Hot paths need a load test

- Changes to {{FULL: the hot paths, e.g. "checkout, the event page, holds, door scan or fulfillment"}} need a {{FULL: the load-test tool, e.g. "Murmur"}} load test before merging, against staging, at least 3× the largest expected peak.

# Quick decision guide

| Situation | Do this |
|---|---|
| List can grow with usage | Keyset pagination, 50 per page |
| User wants "everything" | Background export job → object storage → link |
| Need totals or charts | Summary endpoint (SQL), never client-side |
| Decrement stock / claim a seat | One conditional `UPDATE … WHERE remaining >= n RETURNING` |
| Change status | Compare-and-set on the current status |
| "Create if not exists" | Unique constraint + `ON CONFLICT` |
| Webhook or retryable request | Idempotency key with a unique constraint |
| Must choose between statements in JS | Short transaction, row locks, no external calls |
| Send email / call an external API after a write | Enqueue after commit + reconciler |
| Work on thousands of rows | Batched jobs of ≤ 500 with a cursor |
| Same data read by many requests | Cache (if allowed) with bust-on-write |
