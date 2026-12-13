Read `backend/ProgrammingStyle.md` before editing anything in `shared/`. Its naming, catalog and comment rules apply here.

`shared/` is the API contract. The backend validates against it, {{PROJECT}}'s apps type against it, and {{FULL: what is generated from it, e.g. "the OpenAPI spec and the public SDK are generated from it"; drop the clause when nothing is}}. A change here is a change to what every caller depends on.

# Rules
- `shared/src/types` has two trees that mirror each other 1:1: `native/` for plain TypeScript types and `zod/` for zod schemas. Never mix them in one file.
- Route shapes mirror the route's path: `api/v1/accounts/create.ts` has `zod/api/v1/accounts/create.ts` (`ParamsZod`) and `native/api/v1/accounts/create.ts` (`Params`, `Response`). See `backend/api/AGENT.md`.
- Domain shapes live in `native/<system>/` and `zod/<system>/`, with the same system names as `backend/services/`.
- {{FULL: any further family of shapes and where it lives, e.g. TicketBase: "Webhook payloads live in `native/webhooks/` and `zod/webhooks/`, one file per event type"; drop the line when there is none}}
- The response shape every route returns is `native/api/ApiResponse.ts`; lists are `ApiList`. Never define another envelope.
- Error catalogs are `native/<system>/errors.ts` and permission catalogs `native/<system>/permissions.ts`; cross-cutting errors are `native/generalErrors.ts` (`backend/ProgrammingStyle.md`). Their `CODE`s and `KEY`s are public and never renamed.
- Only what crosses the API goes here. Backend-only or sensitive shapes stay in `backend/types`. App-only view shapes stay in the app.
- `shared/` imports nothing from `backend/`, `apps/` or `packages/`.
- Imports inside `shared/` are relative and name the `.ts` file. Others import it as `@{{SCOPE}}/shared/types/…`.

# Changing the contract
- Changes inside `v1` are additive only: new optional fields, new types, new routes.
- Every field gets a `.describe()` written for an agent reading the generated docs. It is the one place a sentence about a field is allowed, because it becomes public documentation, not a code comment.
- A contract change is opt-in and a big change (root `AGENT.md`). Name it and get an explicit yes first.
