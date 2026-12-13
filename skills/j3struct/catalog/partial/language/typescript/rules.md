# Naming

- camelCase for variables, functions and object keys (`accountId`, `userGet`).
- SNAKE_CASE (all caps) for constants and settings: env-derived config, catalogs and their keys, fixed option lists, timing values (`CORS_ALLOWED_ORIGINS`, `ACCOUNT_ERRORS`, `EMAIL_ALREADY_EXISTS`, `SESSION_TTL_MS`).
- PascalCase for types, classes and components (`User`, `UserError`). A type is PascalCase even when it is a union of strings.
- A zod schema is its type's name plus `Zod` (`User`, `UserZod`), so both import into one file without a collision.
- A function name is `{system}{Type}{Context}`: the system it belongs to (matching its system folder), then what kind of action it is, then whatever narrows it down: `userGetData`, `userCreate`, `ticketCreateEntry`. The name is recognizable on its own in a stack trace, an import list or a log line, without its file path beside it.
- Function names are unique across a workspace, so a name from a log line or a stack trace finds exactly one definition.
- A utility that belongs to no system uses its concern as the system (`phoneNumberFormat`, `idCreate`).

# Comments

- No `//`, `/* */`, JSDoc headers or section markers, in `.ts`, `.tsx` or any file they ship with.
- If something seems to need a comment, rename it, split it, or move the reason into the decision doc it belongs to (root `AGENT.md`, "Docs").

# Catalogs

A fixed set of entries the code refers to by key (error messages, permissions, option lists) is a catalog:

- One `as const` object per system, named `<SYSTEM>_<KIND>S` (`ACCOUNT_ERRORS`), with SNAKE_CASE keys and one entry per distinct case.
- Typed with `satisfies <Kind>Catalog` when the side defines that shape, so a malformed entry fails the type check.
- Code references the entry (`ACCOUNT_ERRORS.ACCOUNT_NOT_FOUND`), never retypes its string at the call site.
- Entries that belong to no one system go in one general catalog of the same shape (`GENERAL_ERRORS`).

# Settings

- A setting (a limit, a timeout, a TTL) is a SNAKE_CASE constant at the top of the one file that uses it, never in a central config object.
- A value that differs between local, staging and prod is an env var, read once, in the file that owns that integration.

# Types

- A type used only inside one file stays inline in that file.
- A type used by more than one file goes in its workspace's types folder, under its system. Never redeclare it beside each user.
- A shape that crosses the API (params, responses, domain entities) lives in `shared/src/types`, never as a workspace-local copy. If it already exists there, import it; don't declare a look-alike.
- Derive a type from its schema (`type User = z.infer<typeof UserZod>`) instead of writing it twice.

# Erasable TypeScript only

- Only erasable TypeScript: no `enum`, no `namespace` with code, no parameter properties. Node runs `.ts` files by stripping their types, so syntax that needs a compiler to emit code can't run, and code shared between sides has to run there.
- A closed set of values is an `as const` list, with its union type derived from it.
