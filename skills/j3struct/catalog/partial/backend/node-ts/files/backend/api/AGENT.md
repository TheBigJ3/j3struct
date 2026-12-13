# Rules
- Folder structure IS the route. Each file's path relative to `api/`, extension stripped, is its route path: `api/v1/<surface>/<system>/<action>.ts` is `/v1/<surface>/<system>/<action>`. `loaders/routeLoader.ts` walks the version folders and registers every file. Never hand-write a route string or add a route to a list (`backend/AGENT.md`, "No running lists").
- Files directly in `api/` are the route system itself (`defineRoute.ts`), never routes. Every route is inside a version folder.
- Routes live under their API version (`api/v1/`), then by surface (who calls it), then by system:
  {{FULL: the surfaces, one sub-bullet each with who calls it. TicketBase: "`api/v1/<system>/` is the Project API: what organizer sites and the SDK call, inside one environment. / `api/v1/manage/<system>/` is the Management API. / `api/v1/staff/<system>/` is the console's staff-only API. / `api/v1/hooks/<provider>/` receives inbound webhooks."}}
- A route that receives a signed webhook gets its body unparsed, because the signature covers the exact bytes; it verifies before reading anything.
- One file = one route = one HTTP method. Two actions on the same thing are two files in the same folder (`list.ts`, `create.ts`), never a switch on the method.
- Ids are parameters, not path segments: `GET /v1/accounts/get?accountId=acc_…`.
- Route files are thin: call a service, shape the result. No DB or business logic in `api/`; it belongs in `services/`, or `mq/` for queue work.
- {{FULL: who may call what, when it's a decision, e.g. TicketBase: "There are no private routes for TicketBase's own dashboard. If the dashboard needs something, it's a route any organizer can call with the right access. Only `staff/` is TicketBase-only."; drop the line when there is none}}

# Writing a route

Everything about a route is in its file. The default export is `defineRoute(...)`:

```ts
export default defineRoute({
  method: "POST",
  auth: ["session", "secret"],
  permission: ACCOUNT_PERMISSIONS.WRITE,
  rateLimitPoints: 5,
  params: ParamsZod,
  handler: async ({ params }): Promise<RouteResult<Response>> => {
    const account = await accountRename(params.accountId, params.name);
    return { data: account, message: "Account renamed" };
  },
});
```

| Field | Means |
|---|---|
| `method` | `GET`, `POST`, `PATCH` or `DELETE` |
| `auth` | Every way the route may be called, tried in order; the first whose credential is on the request is used. `"none"` means public and always goes last |
| `permission` | Optional. A catalog entry from `shared/` the matched caller must hold, checked by that auth kind in the same query that identifies the caller |
| `rateLimitPoints` | What one call costs from the caller's bucket. Required; `0` means no limit and is a deliberate choice |
| `params` | The route's `ParamsZod`. `GET` and `DELETE` read the query, `POST` and `PATCH` the JSON body. Invalid params never reach the handler: the caller gets `PARAMS_INVALID` with every issue listed |
| `handler` | Receives `{ params, context, request, response }`, typed from the fields above |
{{FULL: one row per further field the loader enforces, e.g. TicketBase: "| `appOnly` | Only TicketBase's own apps may call the route, for the routes that create browser sessions |"; nothing when there is none}}

- The handler returns `{ data, message? }`. The route system wraps it in the response shape with the `requestId`. Annotate the return as `Promise<RouteResult<Response>>` with the route's `Response` from `shared/`.
- Each route is held to the trip budget in `backend/Scaling.md`, "Round trips": the handler aims for one statement.
- `context` holds the `requestId` and the `actor` the matched auth kind produced, typed from the kinds in `auth`. A handler never branches on which credential was used.
- Use `response` directly only to set a cookie. If the handler sends the response itself, the route system sends nothing.
- Throw `UserError` from a catalog for what the caller caused; let anything else become a `ServerError` (`ProgrammingStyle.md`, "Errors"). Never catch an error just to reshape it.
- Every route's shapes live in `shared/src/types`, mirroring the route's path: `api/v1/accounts/create.ts` has `shared/src/types/zod/api/v1/accounts/create.ts` (`export const ParamsZod`) and `shared/src/types/native/api/v1/accounts/create.ts` (`export type Params`, `export type Response`). This is unconditional, even for a route no frontend calls yet: one contract both sides import can't drift.
- Only `Params` gets a zod schema; it crosses a trust boundary. `Response` is a plain native type, already guaranteed by the type system.
- Audit-worthy actions (staff actions, refunds, key creation and revocation, role changes) are logged explicitly in the handler after the service call succeeds, never inside the service.
- Public API changes are additive within `v1`: new optional params, new response fields, new routes. Removing or renaming anything a caller might use needs a new version, which is a big change (root `AGENT.md`).
{{APPEND tenancy}}

# Auth kinds

`auth` names kinds from `middleware/auth/` (`middleware/AGENT.md`):

{{FULL: the auth kinds, one bullet each with the credential it reads and what it may hold, e.g. TicketBase: "`publishable`: `pk_` keys and up; `secret`: `sk_` keys; `session`: a logged-in account, with `permission` checked against the member's role; `staff`; `none`"}}

A kind can be listed only once its file exists; the loader refuses to boot otherwise.

# New route fields

- A `defineRoute` field comes with the feature that first needs it, and the loader enforces it (a bot check on public routes that send email, an `Idempotency-Key` on retryable writes). A field the loader doesn't enforce is never added.
