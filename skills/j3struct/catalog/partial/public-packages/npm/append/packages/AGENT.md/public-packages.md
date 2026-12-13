{{IF frontend/react-vite}}`packages/` has two kinds of package with different rules: public, below, and internal ("Internal packages"). Check which one you're in first.

{{END}}# Public packages

They run inside {{FULL: whose apps install them, e.g. "organizers' apps"}}, which {{PROJECT}} doesn't control and can't update. Why the public packages exist and what they must do: `Docs/initial/{{FULL: the initial decision on the SDK, e.g. "05-sdk-and-agents.md"}}`.

{{FULL: one row per public package, the core package `js` first. Example from TicketBase:

| Package | Holds |
|---|---|
| `js` (`@ticketbase/js`) | Typed API client for the Project and Management APIs, generated from the OpenAPI spec. TicketBase's own apps use it too |
| `react` (`@ticketbase/react`) | Thin React hooks over `@ticketbase/js` |
| `cli` (`@ticketbase/cli`) | `ticketbase login`, `init`, `deploy`, `keys`, `logs` |
| `mcp` (`@ticketbase/mcp`) | MCP server for organizers' agents |
}}

A public package's folder is created when it's first built.

- **Dependencies:** as few as possible. `@{{SCOPE}}/js` uses `fetch` and nothing else at runtime. A framework package peers on its framework only. Never pull in {{PROJECT}}'s app stack (axios, zustand, react-query, Tailwind).
- **Semver for real:** every exported function, hook, type and CLI flag is public. Removing or changing one is a major version with a migration note.
- **No styling, no markup opinions.** The SDK returns data and actions. The integrator's agent does the design.
- **Logic only in `@{{SCOPE}}/js`.** {{FULL: the flows that live there, e.g. "Holds, checkout, order waiting, login and tracking"}} are framework-free objects there. A framework package only subscribes to them and cleans up; a behaviour that exists only in a binding is a bug.
- **Generated where possible:** `@{{SCOPE}}/js` types and methods are generated from the OpenAPI spec{{IF backend/node-ts}}, which is generated from `shared/`{{END}}. Never hand-edit generated files; change the source and regenerate.
- **{{FULL: how `@{{SCOPE}}/js` authenticates, e.g. "Three ways to log in: `@ticketbase/js` takes a key, a login token (CLI, MCP), or the browser's session cookie (TicketBase's dashboard)."}}**
- **Safe by default:** nothing in a browser package accepts a secret key ({{FULL: the secret key prefixes, e.g. "`sk_`, `rk_` or `ok_`"}}). If one is passed in a browser, it throws with a message telling the agent where secret keys belong.
- **Errors carry the API's `code`** so an agent can branch on it.
- **Each public package has a `README.md`** written for the integrator's agent: install, one working example per hook or command, and the rules from `Docs/initial/{{FULL: the same SDK decision file}}` on what the integrator's agent is told. This is the one place a package README is wanted, because it's published documentation.
- **Tested against a real sandbox environment** in CI before every release, not just with mocks.
