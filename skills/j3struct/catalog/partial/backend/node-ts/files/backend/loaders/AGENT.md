# Rules
- A loader runs exactly once, at startup: never on a request path, never lazily on first use.
- A loader stands up a resource (a pool, a client, a connection) or wires up a subsystem (routes, workers) that the rest of the app depends on. It holds no business logic.
- One resource or subsystem per file, named `<thing>Loader.ts` (`postgresLoader.ts`, `redisLoader.ts`, `routeLoader.ts`).
- Read the resource's required env at the top of its loader and fail fast if it's missing. Env reads for one resource are never scattered across the codebase.

# Two shapes

- **Resource loader** (`postgresLoader.ts`, `redisLoader.ts`): creates the client or pool as a side effect of importing the file, and exports it as a singleton const (`export const db = …`). No init function: importing the module is the load. A part of the app that needs the same resource on isolated capacity (its own pool, so it can't starve the shared one) gets a separate loader file, not a parameter on the existing one.
- **Setup loader** (`routeLoader.ts`): exports an async function (`loadRoutes(app)`) the entry point calls once during boot, because it needs something created earlier in startup passed in.

# Specifics
- Jobs and requests never share a pool: each process type boots its own `postgresLoader`, sized and timed out by its own env (`POSTGRES_POOL_MAX`, `POSTGRES_STATEMENT_TIMEOUT_MS`), so a backed-up queue can't take the connections requests need.
- A setup loader that finds files by walking a folder checks each one at boot and refuses to start with a message naming the file and the fix (`backend/AGENT.md`, "No running lists").
- Loaders may import other loaders' singletons. Nothing outside `loaders/` constructs these resources; it imports the loader's export.
- A resource's own failure modes (a pool's `'error'` event) are handled inside its loader, never left to crash the process.
