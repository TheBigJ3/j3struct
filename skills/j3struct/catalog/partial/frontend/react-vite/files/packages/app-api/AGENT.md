`@{{SCOPE}}/app-api` is how {{PROJECT}}'s own apps call the API.{{IF public-packages/npm}} The apps call it through `@{{SCOPE}}/js`, the same SDK integrators use, wherever the SDK covers the route: {{PROJECT}} is the SDK's first user, so its gaps and bugs show in the apps before an integrator meets them. A screen that needs data no public route gives gets a new public route, never an app-only one.{{END}} This package holds route definitions in `src/api/`{{IF public-packages/npm}} for the routes the SDK doesn't cover{{END}}, `apiLayer.ts` in `src/features/` that calls them, `defineRoute` and friends in `src/types/native/routeTypes.ts`, and the data hooks. Every app keeps the same `api/` shape in its own `src/api/` (`apps/AGENT.md`); these rules govern both.

# Data hooks
- `useApiQuery`, `useApiList` and `useApiMutation` take {{IF public-packages/npm}}either an SDK call or {{END}}a route definition, so a screen never cares how the call is made.
- Query keys are built from the call and its params{{FULL: plus whatever scopes the data, e.g. ", and the organization, project and mode, so sandbox data can't show in live mode". Empty when nothing does}}. Never typed by hand.
- `useApiList` reads cursor pages (`useInfiniteQuery`) and keeps its filters, sort, search and cursor in the URL.
{{IF public-packages/npm}}- The SDK client is created once, in the app's `features/{{SCOPE}}.ts`, and sends the session cookie. Never a key.
{{END}}- The data hooks live in the app's `hooks/` and the request functions in its `features/apiLayer.ts` until a second app needs them; then they move here.

# Rules
{{IF backend/node-ts}}- Route definitions are generated from the backend's `api/` tree and `shared/`. Never hand-write or hand-edit one; regenerate it.
{{END}}- Folder structure mirrors the backend's `api/` tree: `api/v1/events/create.ts` here calls the backend's `api/v1/events/create.ts`. A route is findable on either side without tracing `apiPath` strings.
- One file = one route = one exported route definition, `export default defineRoute<Params, Response>({ ... })` from `types/native/routeTypes.ts`. Nothing else lives at the top level of the file: no request logic, no calling code.
{{IF backend/node-ts}}- A route file never inlines its param or response shape. It imports `Params` and `Response` from `@{{SCOPE}}/shared`, from the file mirroring the route's path (`native/api/v1/events/create.ts`), the same file the backend types against, so the two sides can't drift apart.
{{END}}- `defineRoute`'s generics are `<Params, Response>`; `Params` is `undefined` for a route that takes none. `identifier` is a short unique name for the route, `apiPath` is the literal backend path it hits, `sendAuth`/`sendCredentials` control whether `apiLayer.ts` attaches the auth header and cookies.
- Routes are called through `apiGetRequest` / `apiPostRequest` (`apiLayer.ts`). Pass the route definition, then params matching its `Params` type.
- `ApiResult` is a discriminated union on `success`. Always check `res.success` before touching `res.data`; a failed request carries only `error`, `httpStatus` and `headers`. A `success: false` with a `code` and `message` is an expected failure to branch on, not something to throw past (`apps/ProgrammingStyle.md`, "Errors").
- All HTTP goes through {{IF public-packages/npm}}the SDK client or {{END}}`apiLayer.ts`. Never `axios` or `fetch` anywhere else.
- `routeTypes.ts` is shared `api/` infrastructure: it stays flat at `types/native/`, not in a system folder.

# Example

`api/v1/events/create.ts`:
```ts
import { defineRoute } from "@typings/native/routeTypes"
import type { Params, Response } from "@{{SCOPE}}/shared/types/native/api/v1/events/create"

export default defineRoute<Params, Response>({
  identifier: "eventsCreate",
  apiPath: "/v1/events",
  sendAuth: true,
  sendCredentials: true,
})
```

Call site, in a component's `logic/`:
```ts
const res = await apiPostRequest(eventsCreate, { name, startsAt })
if (!res.success) return toast.error(res.error.message)
eventCreationSetId(res.data.eventId)
```
