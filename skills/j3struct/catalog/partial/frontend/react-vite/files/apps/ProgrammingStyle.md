# Scope

This file covers every frontend workspace: {{PROJECT}}'s apps in `apps/*` and the internal `packages/app-*`. Its "Components" section is the one source of the component rules, for every app and for `@{{SCOPE}}/app-ui`.{{IF public-packages/npm}} The public packages follow its naming, error and comment rules too, plus their own rules in `packages/AGENT.md`.{{END}}

# Before editing

Before editing any file, read its `AGENT.md` chain (per the root `AGENT.md`). Those files are the authority on structure and conventions specific to each app and package; this file only covers what's common across all of them.{{IF backend/node-ts}} These are the same norms `backend/ProgrammingStyle.md` sets; the frontend doesn't get a looser version of them. When in doubt on the frontend, do what the backend does.{{END}}

{{RULES language/typescript}}

# Frontend naming

- Hooks keep React's `use` prefix, then the same `{system}{Context}` shape: `use{System}{Context}` (`useCreateEventForm`, `useEventCountdown`). Generic hooks in `hooks/` name what they give back (`useElementWidth`, `useNow`).
- The system in a name matches its `components/system/<system>` and `types/native/<system>` folders. A system-less utility in `features/` uses its concern as the system (`phoneNumberFormat`, `spotifySearchTracks`).
- Event handler props are `on{Event}` (`onChange`, `onClose`); the function passed to them is named for what it does, not `handle{Thing}` (`form.setName`, `form.openSummary`).

# Frontend comments

- No JSX section markers like `{/* Left: main content */}`, and no comments in `.css` files either. If a block needs a label to be understood, it's a subcomponent or a named function.

# Errors

The frontend never shows a raw thrown error or an inline hard-coded message string to the user. Two kinds of failure, handled differently{{IF backend/node-ts}}, the client-side mirror of the backend's `UserError`/`ServerError` split{{END}}:

- **Expected failures**: a request that comes back `success: false`, invalid form input, a feature that isn't available. These are branches of normal flow: check `res.success` (per `packages/app-api/AGENT.md`), branch on the result, and surface a message to the user (`toast.error(...)` or an inline field error). Never `throw` past them.
- **Unexpected failures**: something that can only mean a bug or a broken invariant (a required DOM node missing, a state that should be unreachable). `throw new Error(...)`. Don't silently swallow it or paper over it with a fallback.
- The one place an expected failure is converted into a throw is a react-query `queryFn` (`useApiQuery` in `@{{SCOPE}}/app-api`), because that's how react-query learns a query failed. Don't do it anywhere else.

## Error catalogs

Every user-facing failure message belongs to a catalog: `types/native/<system>/errors.ts`, one `<SYSTEM>_ERRORS` object per system:

```ts
export const CREATE_EVENT_ERRORS = {
  NAME_REQUIRED:   { STATUS: "INVALID_INPUT", MESSAGE: "Give your event a name" },
  POSTER_REQUIRED: { STATUS: "INVALID_INPUT", MESSAGE: "Upload your flyer" },
} as const

export type CreateEventErrorKey = keyof typeof CREATE_EVENT_ERRORS
export type CreateEventError = (typeof CREATE_EVENT_ERRORS)[CreateEventErrorKey]
```

- `STATUS` is the semantic string code. `MESSAGE` is the exact user-facing text. No `HTTP` field: nothing on the frontend responds with a status code.
- A message used exactly once and never branched on may stay inline, but anything that's validated, re-shown, or checked belongs in the catalog.
- When the message comes from the backend (`res.error.message`), show that. Don't re-catalog a message the backend already owns.

# Frontend types

- A type used by a component and its own subcomponents lives in that component's `logic/types.ts` and is imported down.
- A type used across systems, or by `features/`, `stores/` or `hooks/`, goes in the workspace's `src/types` (`apps/AGENT.md`, "types/").

# React

- The React Compiler memoizes at build time. Don't write `useMemo`, `useCallback` or `React.memo`; add one only when a profile shows the compiler missed a case.
- `ref` is a normal prop. No `forwardRef`.

# State

Put state in the first place that fits. API data copied into a store goes stale, and state kept out of the URL breaks links and the back button.

| The state is | Put it in | Example |
|---|---|---|
| Data from the API | react-query, through the data hooks ("Shared systems") | a list of orders, an event, the signed-in person's role |
| Something that should survive a reload or a shared link | the URL (`useUrlState`) | the open tab, filters, search, the selected row, the cursor |
| Used by one component and its children | `useState`/`useReducer` in `logic/use<ComponentName>.ts` | a menu being open, a confirmation step |
| A form being filled in | `useApiForm` | the details being edited |
| App machinery with its own lifecycle | a layer store (`packages/app-core/AGENT.md`) | the session, the live stream, the popup stack |
| Unsaved data filled in across several unrelated pages | a zustand store | a multi-step creation draft, the sign-up flow |

- Start with `useState`. Lift it to the nearest shared parent when a sibling needs it. Move it to a store only when unrelated trees need it.
- NEVER copy API data into `useState` or a store. react-query caches it, refetches it and receives live updates; a copy goes stale.
- {{FULL: what every URL carries so a link opens the same screen in the same context, e.g. "The organization, project and mode the member is working in are part of the URL. The workspace store reads them from there and never holds its own copy." Drop the line if nothing scopes the app}}
- React Context only for components that work as a group inside one tree, like `Form` and its `FormField`s. Never for app-wide state.

# Shared systems

Before writing something a screen needs, use the system that already does it:

{{FULL: one row per shared system a screen should reach for instead of building its own: the need, then the hook, component or file that answers it and the package it lives in. Example from TicketBase:

| Need | Use |
|---|---|
| Read one thing from the API | `useApiQuery` (`@ticketbase/app-api`) |
| A list | `useApiList` with `DataTable` |
| Change something | `useApiMutation` |
| A form that saves | `useApiForm` (`@ticketbase/app-core`) |
| Refresh a screen when something changes | an entry in `liveInvalidation.ts` (`@ticketbase/app-core`); `useLiveEvent` only for what the map can't express |
| Hide what a role can't do | `useCan` / `<Can>` from the workspace store. The API still enforces every permission |
| Money or dates | `money.ts` and `eventDateTime.ts` (`@ticketbase/app-core`) |
| A chart | the `Chart*` components in `@ticketbase/app-ui`, built on `@tanstack/charts` |
| A tab or a page in the navigation | the app's tab registry (`features/*Tabs.ts`) |
| Data for a screen whose API doesn't exist yet | `unbuiltData` over `src/fixtures/`: the empty state in the app, the fixture in tests (`apps/AGENT.md`) |
}}

- When nothing fits and a second screen needs the same thing, build it once (`features/`, `hooks/` or `template/`) instead of copying it. Move it to a package once a second app needs it.

# Components

Every component {{PROJECT}} writes follows these rules: in every app's `src/components/` and in `@{{SCOPE}}/app-ui`.

## Folders
- Inside an app, `components/` has two top-level folders: `template/` and `system/`. Never put a component directly in `components/` itself.
- `template/` holds components used widely across the app (buttons, inputs, modals), with no knowledge of a specific feature. If a component reaches into one feature's data or only makes sense on one screen, it doesn't belong here.
- `system/` holds components scoped to one system, with the same system names as the backend{{IF backend/node-ts}} (`services/<tier>/<system>/`, `types/native/<system>/`){{END}}. One folder per system, e.g. `system/orders/`, `system/events/`.
- Every component, under `template/` or at any depth under `system/`, follows the same recursive schema:
  ```
  ComponentName/
    ComponentName.tsx
    .css          (only if it needs the styling in "CSS" below)
    logic/        (only if it has logic, see "Display vs. logic")
    components/   (only if it has subcomponents)
      SubComponent/   (same schema, recursively)
    popup/
  ```
- The component file is named after its folder (`TicketMain/TicketMain.tsx`), not `index.tsx`, so editor tabs and imports show the component's real name.
- A component gets a `components/` subfolder only once it has subcomponents that belong to it and nowhere else. Don't scaffold empty folders in advance.
- A subcomponent stays under its parent's `components/` only while that parent alone uses it. Once a second component needs it, promote it to the nearest shared ancestor's `components/`, or to `template/` if it's generic. Never import it out of another component's private folder.
- !IMPORTANT Don't nest a page that is its own system inside another system's folder just because the names are related. Each system gets its own folder at the same level:
  ```
  system/events/                 ✗ wrong
  system/events/EventCreation/

  system/events/                 ✓ right
  system/eventCreation/
  ```

## Display vs. logic
The `.tsx` is display, `logic/` is everything else{{IF backend/node-ts}}: the same split as the backend's thin `api/` route and its `services/` functions{{END}}.

- `ComponentName.tsx` only renders. No function definitions, no `useState`/`useEffect`, no data shaping, no constants or option lists. It calls one hook, `use<ComponentName>` from `logic/use<ComponentName>.ts` (`const section = useEventTicketsSection()`), and wires the result into JSX. From `logic/` it imports only that hook, and `types.ts` when it needs a type.
- `logic/` holds the rest, one concern per file. One file with every handler, constant and type grew too big to find anything in; small named files are easier to find and change (the owner's rule):

  | File | Holds |
  |---|---|
  | `use<ComponentName>.ts` | The one hook the `.tsx` calls: the component's state and effects, wiring the other files together. Always present when `logic/` exists |
  | `<componentName><Concern>.ts` | One concern each: the handlers for one action, a derived value, shaping data for display (`orderDetailRefund.ts`, `orderDetailTimeline.ts`). Plain functions that take arguments and return values wherever they can; the hook holds the state |
  | `constants.ts` | SNAKE_CASE constants and option lists |
  | `types.ts` | Types the component's subcomponents import |

- Create a file only when it has something to hold. While the hook does one job, everything stays in `use<ComponentName>.ts`. Split a concern into its own file once the hook does more than one: two actions, or an action plus data shaping.
- A component with no state, handlers, constants or derived values has no `logic/` folder.
- Inline arrow callbacks in JSX are fine only as one-line glue (`onClick={() => form.setOpen(true)}`). Anything with a branch or more than one statement is a named function in `logic/`.
- Reach the backend only from `logic/`, through the data hooks and `apiLayer.ts` (`packages/app-api/AGENT.md`). Never from the `.tsx`.
- User-facing failure text comes from the system's error catalog ("Error catalogs" above), not a string typed into the `.tsx`.
- No comments in `.tsx`, `logic/` or `.css`, including JSX section markers like `{/* Header */}`. If a block of JSX needs a label to be understood, it's a subcomponent.

## CSS
- Before writing CSS, look for it in this order and use the first that fits: a token or `press-*` utility in `index.css`, a `template/` component, then the nearest shared parent's `.css`. Write it in the component's own `.css` only when none of them has it.
- The `.css` file is named exactly `.css`, sits at the root of each component, and is imported as `import './.css'`.
- A subcomponent's own styles go in its own `.css`, never in its parent's. CSS that two components under the same parent both need moves up to that parent's `.css`, with classes named after the parent (`.project-home-grid`). It is the CSS version of promoting a subcomponent.
- Tailwind is for quick, simple styling that stays the same at every size: text colour, background, font weight, a text style, a fixed gap or padding, flex direction. It keeps the `.css` files small.
- **Responsiveness is done in CSS, never in Tailwind** (the owner's rule). Breakpoints, container queries, `clamp()` sizes and every value that changes with width or height live in the component's `.css`. Never use Tailwind's responsive or container variants (`sm:`, `md:`, `lg:`, `max-*:`, `@md:` and the like). A property that changes with size lives wholly in the `.css`, never split between a Tailwind class and a breakpoint override.
- Filters, gradients and anything else Tailwind can't express cleanly also go in the `.css`.
- Tailwind classes use only the theme in `index.css`{{IF ui-design/figma}}, which mirrors the Figma file's foundations one to one{{END}}: semantic colours (`bg-surface`, `text-muted`), spacing in px (`--spacing` is 1px, so `p-16` is `space/16`), radii (`rounded-lg`), and text styles (`text-body-strong`). No arbitrary values (`p-[13px]`, `text-[#fafafa]`) and no primitives. A value that isn't on a scale is added {{IF ui-design/figma}}to Figma's foundations first (`Docs/design/AGENT.md`), then {{END}}to `index.css`.
- In a `.css` file, use the same tokens: `var(--color-surface)`, `var(--space-16)`, `var(--radius-lg)`, `var(--icon-md)`.
- A component's `.css` file has one root class named after the component in kebab-case (`TicketMain` → `.ticket-main`), matching the component's own root element. Class names are global (not CSS modules), so this kebab-case-of-the-component-name convention is what keeps them collision-free. Never shorten or genericize the root class name.
- Responsive values (padding, gaps, sizes, anything that changes across breakpoints) are CSS custom properties scoped to the root class, prefixed with the same root class name, set at the base (mobile) level and overridden per breakpoint. The property declaration itself (`padding: var(--ticket-main-padding)`) is written once and never repeated inside a media query:
  ```css
  .ticket-main {
    --ticket-main-padding: 12px;
    padding: var(--ticket-main-padding);
  }

  @media (min-width: 670px) {
    .ticket-main {
      --ticket-main-padding: 23px;
    }
  }
  ```
- Breakpoints are chosen per component, at whatever width that component's own layout needs to change, not from a shared fixed scale.
- A component that adapts to the space it's given uses a container query (`@container`, in its `.css`), not a media query, so the same card works in a wide page and a narrow side panel. Media queries are for the page frame only: rail, sidebar, drawer, tab bar.
- When a component's layout depends on the measured size of some other element rather than the viewport (e.g. sizing `main-content` around a sidebar), don't reach for a media query; it can only see viewport size. Use the `useElementWidth` / `useElementHeight` hooks (`@{{SCOPE}}/app-core`) to measure the actual element, derive the boolean condition in the component, and pass it down as a `data-*` attribute. Then branch on that attribute in CSS instead of a media query:
  ```tsx
  const [ref, width] = useElementWidth<HTMLDivElement>()
  const wide = width > 760

  <div ref={ref} data-wide={wide}>
  ```
  ```css
  .ticket-main[data-wide="true"] {
    --ticket-main-padding: 23px;
  }
  ```
  The condition (`width > 760`) lives in the component, not the CSS. The CSS only ever sees the resulting `data-wide` attribute, the same way it only ever sees a breakpoint in the media-query case above.
- The hooks' first return value is a callback ref, so `ref={ref}` only works when this component renders the element to measure itself. To measure an element it doesn't render (a shared layout node like `#root`, or an ancestor reached by selector), query it once and hand the node to the callback:
  ```tsx
  const [setRef, width] = useElementWidth<HTMLElement>()

  useEffect(() => {
    setRef(document.querySelector<HTMLElement>('#root'))
  }, [setRef])

  const wide = width > 760
  ```
  From here it's the same `data-wide` wiring as above.

# Responsive

Every screen works at every size from 320 px wide up, including the awkward ones between breakpoints: a half-width window, a tablet on its side, a phone in landscape, a 4K screen, 200% zoom (the owner's rule). Breakpoints decide where the layout changes; between them it must still look designed.

- **Fluid between breakpoints.** Sizes and gaps scale with `clamp()`, grids use `minmax()` and `auto-fit`, rows wrap. No fixed pixel width on anything that holds content.
- **Nothing overflows.** No sideways page scroll at any width. Long values (a 60-character name, a long email, $1,234,567.89) wrap or truncate, with the full value on hover and focus. Flex children that hold text get `min-width: 0`. A wide table scrolls inside its card, never the page.
- **Heights are awkward too.** `dvh`, never `vh`. Popups and drawers scroll inside themselves. A sticky header or bottom bar never covers the only way to act. Phones respect the safe areas (`env(safe-area-inset-*)`).
- **Wide screens use the space for content.** Text and forms keep a readable maximum width; a form is never stretched across 2560 px.
- **Touch.** Targets are at least 44 px on touch screens, and nothing is reachable only by hover.
- **Check before calling a screen done:** go slowly from 320 px to 2560 px wide, then try a 360 px-tall landscape phone and 200% zoom.
- **Change the frame, never the window** (the owner's rule). Check a size by changing the page's frame (an iframe at that width and height, or the browser's device emulation), never by resizing the browser window: other agents may be working in the same window, and resizing it disrupts them.

# Motion

Every interface moves{{IF ui-design/figma}} (`Docs/design/AGENT.md`){{END}}: it enters, leaves, and answers a press, a refusal or a change. Motion is built with `motion` and should feel smooth and alive, never slow.

- **One motion setting, applied once at the app root** (the owner's rule): `MotionConfig`'s `reducedMotion` (`"user"`, `"always"`, `"never"`) for `motion`, and `data-motion="reduced"` on `<html>` for CSS whenever motion is reduced. {{FULL: where the setting comes from, e.g. "Members pick System, Reduced or Full in their account settings; System follows the device. The landing page, and the dashboard before login, use System."}}
- **Components never check reduced motion themselves.** No `useReducedMotion`, no `prefers-reduced-motion` media query, no Tailwind `motion-reduce:` or `motion-safe:`. CSS uses the app's `motion-reduced:` variant, which follows the setting. A check in each component is one no toggle can reach.
- **Reduced is not still.** Reduced drops movement, scaling, parallax and loops. Fades and colour changes stay, at 150 ms or less, so every action still answers.
- **Timings and easings come from one file**, `motionTransition.ts` (`@{{SCOPE}}/app-core`), as SNAKE_CASE constants, never typed inline. Roughly: 100 ms for a press, 200 ms for a small change, 300 ms for panels and pages, springs for dragging and reordering. App motion stays under 400 ms; a marketing page may take longer for an entrance.
- **Animate `transform` and `opacity` only.** Never `width`, `height`, `top` or `left`; a size change is a `layout` animation. It holds 60 fps on a mid-range phone.
- **Nobody waits for an animation.** Every animation can be interrupted, input works while it runs, and arriving content is never held back to finish an entrance. A result that someone is waiting on shows at once; its motion runs alongside, never before it.
- **Exits animate too**, through `AnimatePresence`. Lists animate items in, out and on reorder.

# Experience

- **Every control shows it can be pressed** (the owner's rule). A pointer cursor, a hover state on devices that hover, a pressed state, and the focus ring. A control without them reads as text. The base styles in `index.css` give every button, link and radio the pointer cursor; the rest comes from the `press-*` utilities there, picked by what the control is:

  | Utility | For | Hover, then pressed |
  |---|---|---|
  | `press-text` | text links and text buttons (View, More details, Log out) | foreground and an underline, then dimmed |
  | `press-icon` | a bare icon button (close, remove, the bell) | a tint behind it and a foreground icon, then it shrinks slightly |
  | `press-surface` | bordered controls (a chip, a provider button) | a stronger edge and a tint, then a deeper tint |
  | `press-row` | rows in a list or a menu (a sidebar item, a copy field) | a tint, then a deeper tint |
  | `press-option` | one option in a segmented control | foreground text, then a tint |
  | `press-fade` | tiles, tabs and anything with its own artwork | slightly dimmed, then more |

  `Button`, `IconButton` and a card that is one press target carry their own states in their `.css`. A new kind of control gets a new `press-*` utility, never a one-off hover in a component.
- **Every action answers within 100 ms:** a pressed state at once, then progress on the control that started it, then the result. A control waiting on a request shows it and can't be pressed twice.
- **Loading keeps the layout.** Skeletons are shaped and sized like the content, so nothing jumps when data arrives.
- **Show a reversible change before the server confirms it** (`useOptimistic`): marking read, toggles, reordering. Never for money, stock, or anything that sends a message.
- **A confirmation names exactly what will happen** ("Refund $45.00 to Sam Lee"). Offer undo instead wherever the API can reverse the action.
- **Nothing is lost.** A failed save keeps everything typed. Leaving a page with unsaved changes asks first. Back returns to the same filters and scroll position.
- **Empty states** say what belongs there and offer the action that fills them.
- **Errors** say what happened and what to do next, from the error catalog, next to what caused them.
- **Keyboard:** everything is reachable, with a visible focus ring. Esc closes the top popup.
- **Accessible:** real buttons and links, a label on every field, a name on every icon button, text contrast at least WCAG AA in both themes.
