Read `backend/ProgrammingStyle.md` and `backend/Scaling.md` before editing anything in `backend/`.

Each top-level folder (`api/`, `middleware/`, `services/`, `mq/`, `loaders/`, `modules/`, `types/`, `schemas/`, `tests/`{{FULL: any further top-level folder with an AGENT.md of its own, e.g. ", `clickhouse/`, `metrics/`"; nothing when there is none}}) has its own `AGENT.md`. Read it, per the chain rule in the root `AGENT.md`, before touching a file inside that folder.

How to run it locally: `Docs/runbooks/local-development.md`.

# No running lists

A running list is an array, map or switch that has to grow every time a feature is added: a list of routes, of jobs, of auth kinds, of permissions. Forget to add one line and the feature silently doesn't work, and the knowledge of a feature ends up spread across files. Every registration lives in the file it registers (the owner's rule).

- **A thing registers itself by existing.** Its file declares everything about it, and a loader finds it by walking its folder:

  | A new… | Is one file at | Declared with | Found by |
  |---|---|---|---|
  | Route | `api/v1/<surface>/<system>/<action>.ts` | `defineRoute({ method, auth, permission, rateLimitPoints, params, handler })` | `loaders/routeLoader.ts` |
  | Auth kind | `middleware/auth/<kind>.ts` | `defineAuth({ kind, checksPermissions, identify })`, plus its actor type | `loaders/routeLoader.ts` |
  | Job | `mq/jobs/<system>/<job>.ts` | `defineJob(...)` or `defineSchedule(...)` | `mq/workers.ts` |
  | Queue | `mq/queues/<queue>.ts` | `defineQueue(...)` | the jobs that import it |
  | Error | an entry in its system's `errors.ts` in `shared/` | `as const satisfies ErrorCatalog` | the code that throws it |
  | Permission | an entry in its system's `permissions.ts` in `shared/` | `as const satisfies PermissionCatalog`, beside the file's `PermissionGroup` | `loaders/permissionLoader.ts` |
  | Cache | the file that reads it | `cacheDefine(...)` | the file itself |
  {{FULL: one row per further self-registering kind the project has, e.g. "| Metric | an export of its system's file in `metrics/` | `counter(...)`, `gauge(...)`, `timer(...)`, `event(...)` from MetricHouse | `loaders/metricHouseLoader.ts` |"; nothing when there is none}}

- **Adding one never means editing a second file to register it.** If a change makes you add a line to a list somewhere else, the design is wrong. Stop and fix the design.
- **A type that grows per thing is extended by that thing's file too.** An auth kind's actor type is added to `AuthActors` by `declare module` in the auth kind's own file.
- **Loaders check what they find at boot** and refuse to start with a message naming the file and the fix: a file that doesn't export its `define…`, two files claiming one name, a route listing an auth kind that doesn't exist, a permission on a route whose auth can't check it.
- **A list is fine when it is a closed set fixed by a decision**, not something that grows with features: the HTTP methods, the session kinds.
- **Settings live in the file that uses them**, as constants, never in a central config object (`ProgrammingStyle.md`, "Settings").

# Finding the source

Every part of a feature is found from its name, with no search:

| Part | Lives at |
|---|---|
| Route `GET /v1/<system>/list` | `api/v1/<system>/list.ts` |
| Its params schema and response type | `shared/src/types/zod/api/v1/<system>/list.ts` and `shared/src/types/native/api/v1/<system>/list.ts` |
| Its logic | `services/<tier>/<system>/<thing>Methods.ts`, pure checks beside it in `<thing>Checks.ts` |
| Its tables | `schemas/<tier>/<table>.ts` |
| Its errors and permissions | `shared/src/types/native/<system>/errors.ts` and `permissions.ts` |
| Its jobs | `mq/jobs/<system>/` |
| Its tests | `tests/` at the same path as the source |

- Function names are unique across the backend (`ProgrammingStyle.md`, "Naming"), so a name from a log line finds exactly one definition.
- Imports across top-level folders use the aliases in `package.json` (`#api/`, `#middleware/`, `#services/`, `#mq/`, `#loaders/`, `#modules/`, `#schemas/`, `#types/`) and `@{{SCOPE}}/shared/types/…`. Only a sibling in the same folder is imported by relative path. Imports name the `.ts` file.
- Node runs the `.ts` files directly (type stripping): no build step, which is why only erasable TypeScript is allowed.
- Lint enforces the import directions: `modules/` imports only `types/` and modules, the service and schema tiers import only downward, and services and jobs never import Express, `api/` or `middleware/`. `npm run lint` also fails on any comment.

# Logging

- Log through `log` from `#loaders/logLoader.ts` (pino), never `console`.
- A log line about a request carries its `requestId`. Never log secrets, keys, tokens or personal data.
- {{FULL: laptop-only exceptions to the logging rules, each refusing to boot unless `STAGE=local`, e.g. "`EMAIL_TRANSPORT=log` prints whole emails so local development works without SES"; drop the line when there is none}}
- `UserError` is never logged. `ServerError` and anything unexpected are logged by the error handler or the worker, not by the code that throws.

# Processes

One codebase, one Docker image, one entry point per process type:

{{FULL: the process types, one bullet each with what it boots and what it never does. Example: "- `api`: Express. Boots loaders, attaches middleware and routes, listens. Never starts workers.\n- `worker`: boots loaders and `startWorkers()`. Never listens for HTTP."}}

## Many containers, always

Everywhere except a laptop, each process type runs as several containers at once ({{FULL: what runs them, e.g. "ECS tasks"}}), and how many changes all the time with load and deploys. Write every line of backend code as if three copies of it are running right now and one is about to be killed.

- **Any request, stream reconnect or job can land on any container.** There are no sticky sessions, and no code ever asks "which container has this user?"
- **Who a request is comes only from the request**: its session cookie or key, checked against Postgres. Never from anything a container remembers.
- **To reach people connected to other containers, publish to Valkey.** Live updates are pub/sub channels per {{FULL: the channel scopes, e.g. "member, organization, environment and event"}}. Every container subscribes to the channels its own open streams need and forwards what arrives. Rooms that live in one process's memory are never used.
- **What lasts goes to Postgres; what's shared and short-lived goes to Valkey** (`Scaling.md`, "What Redis may hold").

Every process type must be safe to kill at any moment and to run as many copies at once:

- no in-memory state that outlives a request or a job. The one exception is a container's own open streams: the map from a channel to the responses open on this container. It lives exactly as long as those connections, and clients rebuild it by reconnecting;
- no local files;
- no in-process timers (scheduled work is a `defineSchedule` job). A stream's heartbeat is part of that open request, not a timer of the process;
- no migrations on boot (migrations run as a one-off task before deploy).

# Code style

- Functional core, imperative shell: `<thing>Checks.ts` files are the pure core, `<thing>Methods.ts` files are the shell that does the DB, Redis and external work. Full rules in `services/AGENT.md`.
- Business logic is exported functions with unique `{system}{Type}{Context}` names. No service classes, no dependency-injection containers, no `this`.
- Classes only for things with state or a lifecycle: error types (`UserError`, `ServerError`), loader singletons (pools, clients), and small stateful utilities.

# Brand-neutral

The backend holds no one brand's details, so it can serve whoever it serves without a code change:

- No brand names, logos, colours, domains, social links or marketing copy in code.
- User-facing text the backend sends (error messages, email subjects and bodies) is brand-neutral or pulls the brand from settings.
{{APPEND tenancy}}

# Env and secrets

- Platform secrets are one shared set, read from env at boot, injected from {{FULL: the secret store and its path pattern, e.g. "Parameter Store at `/ticketbase/{local,staging,prod}/backend/<KEY>`"}}. Each is read once, in the loader or module that owns its integration, through `requireEnv`.
- Every env var the code reads has an entry, without a value, in `backend/.env.example`.
- `STAGE` (`local`, `staging`, `prod`) says where the code runs. A setting that is only safe on a laptop checks `STAGE` at boot and refuses to start anywhere else.
- Credentials the backend hands out (API keys, tokens, webhook secrets) are stored hashed or encrypted, and never logged.
- Secrets are never committed.

# Entry points

- Each process type's entry point sits at the root of `backend/` and is its composition root: it creates the app or starts the workers, boots loaders, attaches global middleware, and starts listening. No business logic, no route handlers, no queries.
- Env is loaded by Node before any module runs (`--env-file-if-exists=.env` locally, the container's environment elsewhere), never by a library inside the code.
- Resource loaders (`postgresLoader.ts`, `redisLoader.ts`) are plain imports for their side effect. Import them before anything that depends on them.
- Setup loaders (`routeLoader.ts`) are async functions called in dependency order, e.g. `await loadRoutes(app)` after global middleware, before `.listen()`.
- Global Express middleware (`cors`, body parsing with a size limit, request id) is attached on `app` in the entry point, in the order that matters.
