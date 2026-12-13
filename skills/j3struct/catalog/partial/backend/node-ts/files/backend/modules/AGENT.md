# Rules
- `modules/` holds small, general-purpose functions and classes reused across the whole backend, tied to no one feature. Something that only makes sense for one system belongs in that system's `services/` or `mq/` folder.
- Flat, not organized by feature: one file per utility, named for what it exports (`UserError.ts`, `requireEnv.ts`, `idCreate.ts`). These aren't feature code, so there's no per-system folder layer.
- Dependencies flow one way: `api/`, `middleware/`, `services/`, `mq/` and `loaders/` import from `modules/`; `modules/` never imports from any of them. A module may depend on `types/`, on `@{{SCOPE}}/shared`, and on other modules. Lint enforces this.
- One exported function or one small class per file. A file that starts covering a second concern is split.
- A module is side-effect-light on import: plain function and class definitions, at most simple constant setup. Anything that establishes a live resource at boot (a pool, a client, the logger) is a loader (`loaders/AGENT.md`); that's the line between the two folders.
- A module never reaches into `req`/`res`, a job, or a system's rows: it takes plain arguments and returns a plain value or throws, so a route, a service and a job can all call it.
- No local zod schemas or types beyond a trivial inline shape one utility needs for its own signature. A shared shape goes in `types/` (`types/AGENT.md`).

# Specifics
- `UserError` and `ServerError` live here (`ProgrammingStyle.md`, "Errors"). Add a sibling error type only when a distinct class is genuinely needed, never by overloading one with cases it wasn't meant for.
- `moduleFiles` and `moduleDefinitions` are how every loader finds self-registering files (`backend/AGENT.md`, "No running lists"). A new kind of self-registering file uses them, with its own `define…`.
- `idCreate(prefix)` makes every public id ({{FULL: the id prefixes, e.g. "`req_`, `evt_`, `ord_`"}}). Random, never a counter (`Scaling.md`, "What Redis may hold").
- Env readers (`requireEnv`) live here and throw when a required value is missing or malformed.
- A utility that translates a low-level error into something the app can act on (reading a Postgres error code out of a driver error) lives here, and everything that needs it imports it. `errorLogSafe` is the one way an error is prepared for a log line: it keeps query parameters out of logs.
