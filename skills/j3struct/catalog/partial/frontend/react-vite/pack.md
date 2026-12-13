---
factor: frontend
choice: react-vite
picked-when: The project has web apps of its own, built with React
requires: [language/typescript, platform/web-monorepo]
excludes: []
sources: [LateNight-Stelta apps/AGENT.md, apps/ProgrammingStyle.md, apps/*/AGENT.md, packages/AGENT.md, packages/app-api, app-core and app-ui AGENT.md, Docs/decisions/0010-frontend-systems.md, root AGENT.md "Stack"; SteltaBrain Platform packages/AGENT.md, packages/ProgrammingStyle.md, packages/*/AGENT.md, clients/AGENT.md, apps/*/AGENT.md; AdventureWorld frontend/CLAUDE.md, src/*/CLAUDE.md, .claude/ProgrammingStyle.md]
---

The owner's React frontend, as it settled over three projects. Adventure World set the core (the `src/` layout and aliases, `template/` and `system/` components, display in `.tsx` and logic beside it, per-component `.css` named `.css`, error catalogs, `{system}{Type}{Context}` names, layer stores and zustand) and SteltaBrain and LateNight-Stelta kept every one of those rules nearly word for word. LateNight-Stelta then added what's here on top: `logic/` split into one file per concern, the React Compiler, the State and Shared systems tables, responsiveness only in CSS, one motion setting, and `press-*` states on every control. The rules sit in `apps/ProgrammingStyle.md` because every frontend file's chain makes it required reading, so no agent edits a component without them.

## Adds

- `apps/AGENT.md`: the app table, folder layout and aliases, where things go (mirroring the backend's layers), imports, `features/`, `types/`, frontend scaling, prototype-first on fixtures, SEO for the one public app, the mobile-port shape, `main.tsx` and `index.css`.
- `apps/ProgrammingStyle.md`: carries `{{RULES language/typescript}}` right after "Before editing", then adds only the frontend's own: hook and handler naming, comments in JSX and `.css`, errors and the `HTTP`-less error catalog, component types in `logic/types.ts`, the React Compiler, State, Shared systems, Components (folders, display vs. logic, CSS), Responsive, Motion, Experience.
- `packages/AGENT.md` → the `internal-packages` fragment (`append/`): the three internal packages and their rules, filling the marker in the file `platform/web-monorepo` writes.
- `packages/app-api/AGENT.md`, `packages/app-core/AGENT.md`, `packages/app-ui/AGENT.md`: the shared API layer and data hooks, stores and hooks, and shared components. LateNight-Stelta wrote these before the packages held code, so the rules are in place when the second app arrives.
- Root `50-stack`: the apps' line.

## Full-dynamic slots

- `apps/AGENT.md` → the app table (folder, domain, audience); which app is the public, indexed one.
- `apps/ProgrammingStyle.md` → what every URL carries (the tenant and mode, or nothing); the Shared systems table, with TicketBase's as the example; where the motion setting comes from.
- `packages/app-api/AGENT.md` → what scopes every query key.
- `packages/app-core/AGENT.md` → the live-update transport; what every form submit carries (idempotency key, version).
- Root `50-stack` → the product's own libraries (charts, payments, scanners, drag and drop).

## Choices not taken

- One `.ts` beside each `.tsx` holding the hook, handlers, constants and types (Adventure World, SteltaBrain): replaced by `logic/`, the owner's pick, because one file grew to hold everything.
- A one-line comment exception for hidden constraints (Adventure World, SteltaBrain): replaced by no comments at all.
- Tailwind for everything Tailwind can express, including responsive variants (Adventure World, SteltaBrain): responsiveness moved wholly into `.css`.
- Socket.IO for live updates (Adventure World, SteltaBrain): LateNight-Stelta moved to Server-Sent Events; the store rules are transport-agnostic, so the transport is a slot.
- `lenis`, `socket.io-client`, `@react-oauth/google`, `maplibre-gl` in the stack (SteltaBrain): product libraries, not conventions.
- A design-only `clients/` workspace whose sites never call the API and take hooks from a shared core (SteltaBrain): a sibling choice for a project that designs its customers' sites.
- A form library (`react-hook-form`): rejected for the app's own `useApiForm`, so forms check input with the backend's schema and stay inside the stack.
- The prototype world and dev panel (LateNight-Stelta `stores/prototypeStore.ts`, decision 0012): kept out as product machinery. A project that runs a long prototype can add it as its own decision.
- Per-app rules from LateNight-Stelta (the dashboard's look, the door scanner's network budget, the hosted pages' white-label rules, the console's staff rules): product facts, written per app from `full/folder-agent.md`.
