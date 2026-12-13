Read `apps/ProgrammingStyle.md` before editing anything in `apps/`. Components follow its "Components" section, API calls follow `packages/app-api/AGENT.md`, stores and hooks follow `packages/app-core/AGENT.md`.

`apps/` holds {{PROJECT}}'s own frontends. Each is its own deploy, for its own audience:

{{FULL: one row per app: its folder, its domain, who it is for, and a pointer to its own AGENT.md when it has one. Example from TicketBase:

| App | Domain | For |
|---|---|---|
| `landing` | `ticketbase.ai` | The public |
| `dashboard` | `app.ticketbase.ai` | Organization members |
| `console` | `console.ticketbase.ai` | TicketBase staff |
| `edge` | organizer sites | Clients (a Cloudflare Worker, not a React app; see `apps/edge/AGENT.md`) |
}}

Apps never import from each other. Anything two apps need goes in a `packages/app-*` package.

An app that isn't a React app (a Worker, a script) skips the folder layout below. It still follows `apps/ProgrammingStyle.md` for naming, errors and no comments.

Only {{FULL: the one public app, e.g. "`landing`"}} is indexed by search engines ("SEO" below). Every app behind a login sends `noindex` and disallows everything in `robots.txt`.

Every app follows the "Responsive", "Motion" and "Experience" rules in `apps/ProgrammingStyle.md`.

# Stack

New work uses the stack in the root `AGENT.md` and adds no alternatives without the team agreeing. React function components, hooks and zustand. No class components.

# Folder layout

Every React app keeps the same internal layout and path aliases, so the team sees the same shape everywhere:

| Folder | Alias | Holds |
|---|---|---|
| `src/api/` | `@api/*` | Route definitions only, one per backend route |
| `src/assets/` | `@assets/*` | Images and fonts |
| `src/components/template/`, `src/components/system/` | `@components/*` | Components (`apps/ProgrammingStyle.md`, "Components") |
| `src/features/` | `@features/*` | Small reusable functions and client singletons |
| `src/hooks/` | `@hooks/*` | Generic React hooks |
| `src/stores/` | `@stores/*` | State that outlives one component tree |
| `src/types/` | `@typings/*` | App-only types and error catalogs |
| `src/fixtures/` | `@fixtures/*` | Invented data for screens whose API doesn't exist yet |

# Where things go

The frontend mirrors the backend's layering:

| Backend | Frontend | Holds |
|---|---|---|
| `api/` | `api/` | Route definitions only |
| `services/` | a component's `logic/`, `features/` | The logic; a `.tsx` never contains it |
| `modules/` | `features/` | Small reusable functions, one concern per file |
| `loaders/` | `features/` (client singletons), `main.tsx` | Clients created once (`queryClient`, a payment SDK) |
| `types/` | `types/` | App-only types and error catalogs, per system |
| none | `hooks/` | Generic, system-agnostic React hooks |
| none | `stores/` | State that outlives any one component |

Use the same system names as the backend: a system named `events` is `components/system/events/`, `types/native/events/`, `api/v1/events/`{{IF backend/node-ts}}, `shared/src/types/native/events/`{{END}}. Don't invent a new name for the frontend.

# Imports

- Import another workspace by its package name (`@{{SCOPE}}/app-ui`{{IF backend/node-ts}}, `@{{SCOPE}}/shared`{{END}}), never by a relative path into its folder.
- Inside an app, import through the aliases above, never through long relative chains (`../../../`). A relative import is only for a file in the same folder or a direct child. When more than one alias reaches the target, pick the one that leaves the shortest path after it.

# features/

- Small general-purpose functions reused by more than one system, plus client singletons created once at import time. Something only one component tree uses goes in that component's `logic/`.
- Flat, one file per concern, named in camelCase (`apiLayer.ts`, `money.ts`, `queryClient.ts`). If a file starts covering a second concern, split it.
- No JSX and no components. Plain arguments in, plain values out, so a feature stays callable from any `logic/` file, store or hook.
- Dependencies flow one way: components, stores and hooks import from `features/`, never the reverse. A feature may import `api/` definitions, `types/`, shared types and other features.
- A client singleton (`queryClient`) is one top-level export, like a backend resource loader. Import that export everywhere; never construct a second client inline.
- A third-party integration file wraps the vendor's calls and returns {{PROJECT}}'s own shape, so callers never touch the vendor's raw response.
- Each `import.meta.env.VITE_*` is read once, at the top of the file that owns that integration, as a SNAKE_CASE const. Everything `VITE_` is public; apps hold no secrets.

# types/

- `native/` for plain types, `zod/` for schemas (only if the app needs its own runtime validation). Never mix them in one file.
- One folder per system, named as in `components/system/<system>`. A system's primary type is in its `index.ts`, secondary types get their own file, and its error catalog is `errors.ts`.
- Only app-only types live here: view models, option shapes, route handles, error catalogs.{{IF backend/node-ts}} Anything that crosses the API is imported from `@{{SCOPE}}/shared`, never copied here.{{END}}

# Frontend scaling

- Lists use cursor queries (`useInfiniteQuery`). NEVER fetch a whole collection to filter, sort or count it in the browser.
- Totals, charts and stats come from summary endpoints, never computed from raw lists.
- Live updates go through the live store (`packages/app-core/AGENT.md`) and patch or invalidate the query cache. They don't refetch whole lists.
- Long lists render virtualized once they can pass about 200 rows.

# fixtures/

A new app is built first as a clickable prototype on invented data, before its backend exists, then connected to the API one system at a time. Pages and navigation settle while they are still cheap to change.{{IF ui-design/figma}} A page is designed in Figma before it is built, never filled with a placeholder.{{END}}

- One file per system (`fixtures/orders.ts`), typed with the app's `types/native/<system>/`{{IF backend/node-ts}} until the shape moves to `shared/`{{END}}.
- Read only from `logic/`, through functions named `<system>Fixture<Context>` (`ordersFixtureList`). A `.tsx` never imports fixture data.
- Once a system's API exists, the app never shows invented data, so a new account looks new. A screen whose API isn't built yet reads its fixture through `unbuiltData(fixture, empty)` (`features/unbuiltData.ts`): the app gets the empty value and shows the screen's empty state, and the test setup swaps in the fixture so the screen's tests still exercise its design.
- Tests reach built systems through a fake API (`tests/apiFake.ts`), which may build its answers from fixtures.
- The data is invented. Never copy real records from another project or from production.
- When a system's API exists, its fixture file is deleted and its calls become the data hooks in the same change.

# SEO

The public app is the one search engines and AI assistants read, so it is built to be found.

- Every page is pre-rendered to complete HTML at build time, and its content reads without JavaScript.
- Every page has its own title, description, canonical URL, and Open Graph and Twitter image, from one config per page.
- One `h1` per page, headings in order, real `<a href>` links between pages, and alt text on every meaningful image.
- Structured data (JSON-LD) for the organization, the product and its pricing, and FAQs where a page has them.
- `sitemap.xml`, `robots.txt` and `llms.txt` are generated from the page list, never written by hand.
- URLs are lowercase and hyphenated, and never change. A moved page gets a permanent redirect.
- Core Web Vitals on a mid-range phone: LCP under 2.5 s, INP under 200 ms, CLS under 0.1. Images carry their size, come in modern formats with `srcset`, and load lazily below the fold; fonts are preloaded; JavaScript is kept to the minimum.
- Static output only, served from the edge. No API calls on page load. Prices, plan limits and the domain each come from one config, never typed into copy in more than one place.

# An app headed for mobile

An app that will be carried into a mobile app is written so the port reuses its logic:

- **Logic is plain TypeScript.** `features/` and every `logic/` file other than the `use<Component>` hook never touch the DOM, `window` or storage. Flows and what a screen shows are pure functions a React Native app reuses as they are.
- **The platform sits behind one file each**: the camera, the API client, the online state. A mobile app replaces those files, not the logic that calls them.
- **The `.tsx` and `.css` only display.** They are the part a mobile app redraws.

# main.tsx / index.css

- `main.tsx` mounts `<App />` onto `#root` and imports `index.css`. Providers, routes and logic belong in `components/template/App/`.
- `index.css` holds global concerns only: the Tailwind import, `@theme` tokens, `@font-face`, base resets. A style for one component never goes here; it goes in that component's `.css`.
- Every colour, spacing, radius, icon size, font and text style comes from the tokens in `index.css`{{IF ui-design/figma}}, which mirror the Figma file's foundations one to one (`Docs/design/organization.md`, "Foundations"). A token is changed or added in Figma first, then in `index.css`{{END}}. Never hard-code a value a token already holds.
