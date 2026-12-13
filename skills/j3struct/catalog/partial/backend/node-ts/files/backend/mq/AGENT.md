# Rules
- `mq/` is the queue-side equivalent of `api/`: it receives a job and dispatches it, but the work, and the compare-and-set that makes it safe, lives in `services/<tier>/<system>` (`services/AGENT.md`).
- **Every queue and every job is one file that declares itself.** There is no central list of names, queues, handlers or retry settings: `workers.ts` finds jobs by walking `mq/jobs/**`, the same way `routeLoader` walks `api/`. Adding a job is adding one file; adding a queue is adding one file. If a change makes you edit a second file just to register something, the change is wrong.
- **Queues** live at `mq/queues/<queue>.ts`, one per operational profile (concurrency, retries, retention), not one per feature; many jobs share a queue. Default export is `defineQueue({ name, concurrency, jobOptions })`. The file owns everything about the queue. Its name says what profile it is (`email`, `payments`, `webhookDelivery`), so its retry policy needs no explanation. The BullMQ `Queue` behind it opens lazily on first use, bound to the shared Redis client from `redisLoader`.
- **Jobs** live at `mq/jobs/<system>/<job>.ts`, one file per job, with the same system names as `services/` and `types/`. Default export is `defineJob({ name, queue, payload, jobId, handler })` (optionally `delay`), or `defineSchedule({ name, queue, schedule, handler })` for a repeating job. That definition is the job: its `producer` (what services call to enqueue it) and its `handler` (what the worker runs) both come out of it.
- `workers.ts` groups the discovered jobs by queue and boots one `Worker` per queue at that queue's concurrency, routing on `job.name`; an unregistered job name throws. It refuses to boot if a file in `mq/jobs/` doesn't default-export `defineJob` or `defineSchedule`, if two job files declare the same name, or if jobs point at two queue files that declare the same name. Schedules are upserted by the same boot, so a scheduled job needs nothing outside its own file either.

# Writing a job
Keep the file in this order: payload schema, its type, the handler, then the definition that references them.

```ts
const PayloadZod = z.object({
  userId: z.string(),
});

type Payload = z.infer<typeof PayloadZod>;

const handler = async (payload: Payload) => {
  await userWelcomeEmailSend(payload.userId);
};

export default defineJob({
  name: "userWelcomeEmailSend",
  queue: email,
  payload: PayloadZod,
  jobId: (payload) => `user-welcome-email-${payload.userId}`,
  handler,
});
```

- `name` is the job's stored identity: it's what Redis keeps for every queued, delayed and scheduled job. Never rename an existing one; jobs already waiting under the old name would find no handler. A new job's name follows `{system}{Type}{Context}`.
- `payload` is validated by `defineJob` before `handler` runs, so the handler receives a typed, parsed payload. Don't parse `job.data` again. A handler that needs the raw BullMQ job takes it as its second argument.
- `jobId` builds the deterministic id from the payload's business identity; `delay`, when present, returns milliseconds from now (clamped at zero).
- A handler that returns a string reports it as the job's outcome.
- {{FULL: how a job reports back to whoever started it, when the project tracks that, e.g. TicketBase: "A payload carrying `jobRequestId` has its job request marked running before the handler and settled after it: succeeded, or failed with a `UserError`'s code, which also stops retries. Never name it `requestId`: that is the HTTP request's id. A job request whose work spans several batches carries its id into each, and only the last batch settles it."; drop the line when nothing tracks jobs}}
- A job that re-enqueues itself references its own definition from inside the handler (`userDigestSend.producer(...)`), declared as a `const` and exported after.

# Specifics
- Every job must be safe to run at least twice: delivery is at-least-once, never exactly-once. Two layers make that true, and both are required:
  1. `jobId` is derived from the job's business identity (`user-welcome-email-${userId}`, never random), so an obvious duplicate enqueue collapses into the one already queued. This is cheap dedup, not the real guarantee.
  2. The real guarantee is the compare-and-set inside the `services/` function the handler calls: every state-changing write is conditioned on the state it expects (`UPDATE … SET status = 'Y' WHERE status = 'X'`), so a replayed run finds 0 rows and no-ops. `handler` itself performs no unconditional writes.
- A `handler` only orchestrates: call the matching `services/` functions, enqueue follow-up jobs through their `producer`, return the outcome.
- Never call the next transition's function directly from a handler or a service; cross a phase boundary only by calling that next job's `producer`. This keeps every worker interchangeable.
- Persist before you enqueue: the compare-and-set write commits before the next job is scheduled. The queue is the execution layer, not the source of truth; Postgres is.
- Workers are started once, at boot, by `await startWorkers()` in the worker's entry point (`backend/AGENT.md`). Nothing in `mq/` self-starts; a queue opens its connection only when first used, so producers can be imported anywhere.
- `JobDefinition`, `QueueDefinition` and the other shared shapes live in `types/native/mq` (`types/AGENT.md`), never redefined per job.
- Tests for a job mock its queue file (`vi.mock("#mq/queues/email.ts", …)`), assert on the queue's `add`, and call the definition's `producer` and `handler` directly.
{{APPEND tenancy}}
