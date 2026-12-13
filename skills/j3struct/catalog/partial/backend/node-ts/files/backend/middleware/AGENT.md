# Rules
- `middleware/` holds the Express middleware the API runs: global pieces the entry point attaches to every request, and per-route steps `loaders/routeLoader.ts` builds from a route's `defineRoute` fields.
- Middleware never holds business logic. It reads the request, calls a service, and passes on or throws. A route's own logic stays in its handler and services.
- All middleware together makes at most one Postgres trip per request (`backend/Scaling.md`, "Round trips"). An auth kind's `identify` loads in that one statement everything the permission check needs.
- A per-route step exists because a `defineRoute` field asks for it. A route never adds middleware of its own.
- Order per route, set by the loader: rate limit, auth and permission, then the handler and its response. Body parsing and the request id come before all of it, the error handler after.
- One middleware per file, named for what it does. A factory that takes the route's settings (`rateLimit(points)`) is a function returning the handler.
- Throw `UserError` or `ServerError`; never write an error response here. `errorHandler.ts` is the only place errors become responses.
- Per-request values pass on `response.locals` (`requestId`, `actor`, `trips`), typed in `types/native/express`. Nothing is attached to `request`.

# CORS and origins

- The allowed origins are read once, in one module. CORS, origin checks and the session cookie all ask it, so they can never disagree.
- `cors` gives an allowed origin the right to read responses with its cookie, answers its preflights, and adds nothing for anyone else, so the browser hides the response. It never refuses a request on its own: whether a caller may act is decided by auth.
- {{FULL: which routes other sites may read and how their origins are checked, e.g. TicketBase: "Routes a website calls (any route whose auth list holds a kind with `fromSites: true`) get `corsSite` from the loader: any origin may read them. Which sites may use a key is decided by auth: a live `pk_` key from a browser must come from the project's `settings.site.origins`"; drop the line when only the project's own apps call the API}}

# Auth kinds

- Each auth kind is one file, `middleware/auth/<kind>.ts`, default-exporting `defineAuth({ kind, checksPermissions, identify })`. The loader finds it by walking the folder; nothing else registers it.
- The same file adds its actor type to `AuthActors` with `declare module "#types/native/auth/index.ts"`, so `context.actor` in a route is typed from the kinds it lists, with no shared list to edit.
- `identify(request, permission)` returns `null` when this kind's credential isn't on the request, so the next listed kind is tried. It returns `{ actor, allowed }` when the credential is valid, `allowed` saying whether the actor holds the route's permission. It throws a `UserError` when the credential is present but wrong (an unknown key, an expired session). It does no I/O when the credential is absent.
- Identifying the caller and checking the permission are one query, the middleware's whole trip budget. A kind with `checksPermissions: false` can't be listed on a route that has a `permission`; the loader refuses to boot.
- Per-kind rules (where the credential is read from, what the actor carries, how a permission is checked) live in that kind's file and its services, never in `authenticate.ts`.
{{APPEND tenancy}}
