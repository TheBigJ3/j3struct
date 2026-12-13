# Before editing

Before editing any file, check which top-level folder it lives in (`api/`, `middleware/`, `services/`, `mq/`, `loaders/`, `modules/`, `types/`, `schemas/`, `tests/`) and follow that folder's `AGENT.md`. That file is the authority on what is specific to that folder; this file covers what's common to all of them.

{{RULES language/typescript}}

# Errors

Two error classes, both in `modules/`. {{FULL: the decision doc for the API's response shape, e.g. "Why and what the response looks like: `Docs/decisions/0017-api-responses.md`."}}

| | `UserError` | `ServerError` |
|---|---|---|
| For | What the caller caused and we handle: bad input, not found, a conflict, not allowed | What went wrong on our side: a bug, a broken invariant, an outside service failing |
| Thrown as | `new UserError(ACCOUNT_ERRORS.ACCOUNT_NOT_FOUND)`, or with `{ message, details }` to be more specific | `new ServerError("Payment provider returned no client secret for pay_…", { cause, userMessage, error })` |
| Response | The entry's `HTTP`, `CODE` and `MESSAGE` (or the given `message`) | `500`, or the given `error` entry's status (`GENERAL_ERRORS.SERVICE_UNAVAILABLE`). The caller sees `userMessage` or the generic message, plus the `requestId` |
| Logged | Never | Always: the internal message, cause, stack, `requestId` and route |

- If it's a case the caller should handle and it will happen again under normal use, it's a `UserError`. If it can only mean something already went wrong, it's a `ServerError`.
- A `UserError` always comes from a catalog entry. A failure that isn't worth an entry isn't a `UserError`.
- A `ServerError`'s first argument is for us: name the ids and the state, so the log line explains itself.
- Anything else thrown is answered like a `ServerError` with the generic message.

## Error catalogs

Every system's errors are a catalog at `shared/src/types/native/<system>/errors.ts`, in `shared/` because codes and messages are public and the SDK exports them:

```ts
export const ACCOUNT_ERRORS = {
  ACCOUNT_NOT_FOUND:    { CODE: "ACCOUNT_NOT_FOUND",    HTTP: 404, MESSAGE: "No account has this id" },
  EMAIL_ALREADY_EXISTS: { CODE: "EMAIL_ALREADY_EXISTS", HTTP: 409, MESSAGE: "An account already uses this email" },
} as const satisfies ErrorCatalog;
```

- `CODE`: the specific code the response carries, the same as the entry's key. Public and never renamed.
- `HTTP`: the response status.
- `MESSAGE`: the user-facing text.
- The general catalog is `GENERAL_ERRORS`, in `shared/src/types/native/generalErrors.ts`.

## Permission catalogs

<!-- guidance: keep this section and the Permission row in backend/AGENT.md only when the project has roles or keys built from permissions. Otherwise delete both. -->

Each system declares its permissions in `shared/src/types/native/<system>/permissions.ts`, with exactly two exports:

```ts
export const ACCOUNT_PERMISSION_GROUP = {
  KEY: "accounts",
  TITLE: "Accounts",
  DESCRIPTION: "Accounts and their settings",
} as const satisfies PermissionGroup;

export const ACCOUNT_PERMISSIONS = {
  READ: { KEY: "accounts:read", TITLE: "Read", DESCRIPTION: "See accounts and their settings" },
  WRITE: { KEY: "accounts:write", TITLE: "Write", DESCRIPTION: "Change accounts and their settings" },
} as const satisfies PermissionCatalog;
```

- `KEY` is `<group>:<action>`, lowercase with underscores. Public and never renamed, like error codes.
- `TITLE` and `DESCRIPTION` are what the people who assign permissions see. Write them for that person, not for us.
- {{FULL: any further fields an entry carries and what they decide, e.g. TicketBase: "`LEVEL` is `organization` or `project` and decides which tenant header a route needs; `SENSITIVE` marks a permission that moves money or reveals contact details"; nothing when there are none}}
- A route names an entry in `permission:` (`api/AGENT.md`).
- `loaders/permissionLoader.ts` finds every `permissions.ts` at boot and serves the list. A new file or entry needs nothing else. The API refuses to boot on a malformed or duplicated key, or a route requiring a permission no file declares.

# Messages are for agents too

Catalog `MESSAGE`s reach whoever calls the API, often an agent. Write each one so the caller knows what to do next: "No account has this id", never "Something went wrong".
