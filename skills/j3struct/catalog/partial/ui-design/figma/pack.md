---
factor: ui-design
choice: figma
picked-when: UI is designed in Figma before it is built, for web apps or a Roblox game
requires: []
excludes: []
sources: [LateNight-Stelta Docs/design/ and apps/ProgrammingStyle.md "Components", RobZ docs/ui-design/, Slash docs/ui/ (AGENTS.md, figma-rules.md, exports.md, animation.md, screen-brief-template.md) and docs/guides/ui-build.md]
---

The UI designer's role: every screen starts in Figma, big or unclear work as a board of at least three versions, then components from the pick, checked by screenshot and measurement before the owner sees them. One pack serves both platforms because the three source roles were the same role: TicketBase's `Docs/design/AGENT.md` grew out of RobZ's `docs/ui-design/AGENTS.md`, which grew out of Slash's `docs/ui/AGENTS.md`. Most of the file is shared word for word (the board, after the pick, writing it down, the icon padding rule, every Figma pitfall), and what differs is a few lines per section, so the platform lines sit in `{{IF platform/web-monorepo}}` and `{{IF platform/roblox}}` blocks and every shared rule has one source. Two packs would have copied about three quarters of the file and let the copies drift. Where the sources disagreed, the owner's latest rule won: TicketBase's "a board only for big or unclear work" over the Roblox projects' "every new design starts as a board".

Needs one of `platform/web-monorepo` or `platform/roblox`; `requires` can't say "one of".

## Adds

- `Docs/design/AGENT.md`: the role, for both platforms: the reading list, scope, when a design starts as three versions, the board, once a design is locked in, design rules, icons, writing it down, Figma pitfalls.
- `Docs/design/organization.md`: skeleton of where everything lives in Figma: files, pages and page numbers, inside a page, where a component goes, frames, foundations, where components live.
- `Docs/design/roblox.md`, **only with `platform/roblox`**: what Roblox can draw, screens and safe areas at 960 × 540, layout, naming, what every screen hands off (states, the phone version, touch controls, the spec card), the screen brief, images, motion, building by hand in Studio, and the hand-off checklist. Its whole text sits in one `{{IF platform/roblox}}` block; with any other platform the file is empty and is not written.
- A root `70-team` line: designs start in Figma.

## Full-dynamic slots

- `Docs/design/AGENT.md` → the Look file (Roblox), where shared UI components live in code, what every mock carries, the icon set, the icon padding fraction.
- `Docs/design/organization.md` → the Figma files and their keys, screens designed outside their obvious file, the page-number table, the web apps' frames, the foundations (colour collection and modes, spacing, radius, icon sizes, text styles, the decisions behind values), and the components table (empty at setup).
- `Docs/design/roblox.md` → where screen briefs live, the smallest text sizes, the menu frame, the show and hide presets, the UI build helper scripts, the templates folder.

## Choices not taken

- Two packs, `ui-design/figma-web` and `ui-design/figma-roblox`: about three quarters of the role file would have been copied twice.
- Every new design starts as a board (RobZ, Slash): the owner later narrowed boards to big or unclear work in TicketBase, and that rule is the latest.
- Slash's 1920 × 1080 PC frame and 844 × 390 phone frame: the owner's decision is 960 × 540 frames, RobZ's canvas. Slash's measurements (Roblox's controls corner, notch margins, export sizes) are converted to it.
- A Figma → Roblox generator (Slash's first pipeline): the owner's decision against it; it made misaligned, broken UI.
- Slash's page layout (`00 Brief` to `05 Exports`, all screens on `03 Screens`): replaced by TicketBase's page per feature, numbered in flow order, the owner's later rule.
- A `style.md` holding the look and every component's build in numbers (RobZ, Slash): a component's look lives in Figma (root `AGENT.md` → Docs); the look's rules go in the Look.
- A `ui-designer` subagent (RobZ `.claude/agents/ui-designer.md`): not carried; the owner's rule is to do the work yourself and spawn a subagent only when asked. A project that wants one can copy the modeler pack's agent file's shape.
