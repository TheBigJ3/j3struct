# Design: how the Figma files are organized

Where each design lives in Figma. How the work is done: `Docs/design/AGENT.md`.

## Files

- {{FULL: how the designs split across Figma files, and why, e.g. TicketBase: one file per app with a UI, because each app is its own deploy with its own look and users; RobZ: one file for the game's UI and one, `RobZ Admin`, for admin and developer tools}}

| File | {{IF platform/web-monorepo}}App{{END}}{{IF platform/roblox}}Holds{{END}} | Key |
|---|---|---|
| {{FULL: one row per Figma file: its name, what it holds, and its file key, or "not created"}} | | |

- Each file has its own variables{{IF platform/web-monorepo}}, named after its app's `@theme` tokens{{END}}.
- {{FULL: any screen designed in a file other than the obvious one, and why, e.g. TicketBase: client-facing pages and the door scanner live in the dashboard file}}

## Pages

- `General`: every component used in more than one other component, with all its variants (below). The Figma side of the code's shared components. It has no preview, only `Components`; a general component is previewed on a page that uses it.
- `Foundations`: the specimen sheet of the file's variables and styles, every sample bound to the live variable.
- `Prototype`, made when {{OWNER}} asks for one: copies of the previews in the order a person meets them, linked into click-through flows.
- One page per feature, named after its system, the same name the code uses.
  - A feature that is its own system gets its own page, never a section of a related one, as in code.
  - A page is made when its first board is.
- A version 2 of a feature gets a new page. Not decided: what it's named.

### Page numbers

Every page after `General` and `Foundations` starts with a two-digit number: its place in the flow a person walks through, so the file reads in the order the {{IF platform/web-monorepo}}app{{END}}{{IF platform/roblox}}game{{END}} is used (the owner's rule). The Figma page list is kept in the same order.

| # | Page | Where the person is |
|---|---|---|
| {{FULL: one row per page, in the order a person meets them, e.g. TicketBase: `01 Authentication` (logging in, or creating an account), `02 Organizations` (choosing an organization after logging in)}} | | |

- A new page takes the next number after the page a person reaches it from.
- A page that falls between two numbered pages pushes the later numbers up by one, in the same change.
- A level's own pages are numbered under it, in the order its navigation lists them: `05.01 Project: Home`, `05.02 Project: Events` (the owner's rule).
- A page reached from a level but before any of its own pages takes `.00` (`05.00 Project Creation`), instead of pushing the level's pages up.
- A feature that is its own system, reached from one of a level's pages, sits right after that page with a third number (`05.02.01 Event Creation`).

## Inside a page

- `Preview / <Feature>` frames along the top, one per state worth seeing (`Preview / <Feature> <state>`): the feature on a full screen mock, built from component instances.
- A `Components` frame under the previews, with one labelled group per kind (fields, rows, cards, the screen itself).
- Variation boards sit right of `Components` while a choice is open.

## Where a component goes

- **Anything used in many components, with its variations, goes on `General`** (the owner's rule). A component used inside more than one other component moves there whole, with every variant and property, in the same change that adds its second user. Pages use it as instances.
- A component used by only one other component, or only by previews, stays on its feature's page next to that component.
- Icons are one set and all live on `General`, including a new icon with one user, so there is one place to look for them.
- Moving a component between pages keeps every instance linked. Check afterwards that no instance lost its main component.

## Frames

| {{IF platform/web-monorepo}}App{{END}}{{IF platform/roblox}}Screen{{END}} | Main frame | Also shown where the layout differs |
|---|---|---|
{{IF platform/web-monorepo}}| {{FULL: one row per app, e.g. TicketBase: dashboard 1440 × 900, also phone 390 × 844; the door scanner 390 × 844 only; checkout 390 × 844, also desktop 1440 × 900}} | | |
{{END}}{{IF platform/roblox}}| every game screen | 960 × 540, the same frame on every device (the owner's decision) | Xbox and mobile, each on its own 960 × 540 frame |
{{END}}
## Foundations

{{FULL: which file's variables and styles this section covers}}. Values live in Figma; this table says what each collection is for.

| Collection or styles | Modes | Holds | Code |
|---|---|---|---|
| `Primitives` | `Value` | raw colours; hidden from pickers | none, only aliased |
| {{FULL: the colour collection, e.g. TicketBase: `Color` with `Dark` and `Light`; RobZ: `HUD Theme` with one mode, `Noir`}} | | the semantic colours every component uses, each aliasing a primitive per mode | {{FULL: how a colour reaches code, e.g. `var(--color-<name>)`}} |
| `State` | `Default`, `Active` | `color/content`, the colour of icons and labels inside controls; an Active variant sets the mode so they turn to their selected colour | |
| `Spacing` | `Value` | {{FULL: the spacing scale, e.g. TicketBase: `space/2` to `space/64`, a 4 px scale with 2, 6, 10, 14 between}} | |
| `Radius` | `Value` | {{FULL: the corner scale}} | |
| `Size` | `Value` | {{FULL: icon sizes, e.g. `icon/sm` 16, `icon/md` 20, `icon/lg` 24}} | |
| Text styles | none | {{FULL: the text styles and their sizes}} | |

- {{FULL: one line per value that was a decision: what it is for, who picked it, and why}}

## Where components live

One row per group, written in the same change as the component.

| File | Page | Group in `Components` | Components | Pick |
|---|---|---|---|---|
| {{FULL: one row per group, written as components are built; empty at setup}} | | | | |
