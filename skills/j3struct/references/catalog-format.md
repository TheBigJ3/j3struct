# Catalog format

Everything J3Struct can put into a project lives in `catalog/`, sorted by how much of it is decided in advance.

| Tier | Folder | Means | Example |
|---|---|---|---|
| **Base** | `catalog/base/` | The same in every project. Copied with only placeholders filled | The cascade rule, the Docs rules, the commit format, "no Claude attribution" |
| **Partial dynamic** | `catalog/partial/<factor>/<choice>/` | A fixed set of choices, picked by one decision factor. Copied whole once the choice is known | `language/typescript` vs `language/luau`; `ui-design/figma` vs none |
| **Full dynamic** | `catalog/full/` | Many possible answers, scoped to one project. A template with guidance, written from the interview | The project overview, the Words table, the initial decisions, the systems |

A partial file may still hold full-dynamic slots (`{{FULL: …}}`). The tier names who decides the file's shape, not every word in it.

## A pack

Base, and every choice of every partial factor, is a pack:

```
<pack>/
  pack.md        what it is, when it applies, what it adds
  files/         files copied into the project, at their path from the project root
  root/          fragments merged into the project's root AGENT.md, named by section key
```

`files/` and `root/` are each optional. A pack that installs tools lists the commands under `## Setup` in its `pack.md`. A binary file in `files/` (an image) is copied unchanged: markers and placeholders live only in text files.

### pack.md

```markdown
---
factor: backend            # base packs: base
choice: node-ts            # base packs: base
picked-when: The project has a backend, written in TypeScript on Node
requires: [language/typescript, platform/web-monorepo]
excludes: []
sources: [LateNight-Stelta backend/, SteltaBrain backend/]
---

One paragraph: what the pack sets up and the reasoning behind its shape.

## Adds

- `backend/AGENT.md`: …
- `backend/ProgrammingStyle.md`: …

## Full-dynamic slots

- `backend/AGENT.md` → `{{FULL: process types}}`: which entry points the backend runs (asked in the interview's Backend question)

## Setup

Optional. Numbered commands run in the project root once the files are written and the owner has said go, each checked before the next.

## Choices not taken

One line per choice this pack could have made and didn't, and why, so a later project can add it as a sibling choice.
```

## Placeholders

| Placeholder | Filled with |
|---|---|
| `{{PROJECT}}` | The product's name, as written in prose (`TicketBase`) |
| `{{COMPANY}}` | The parent company, when it differs from the product (`Stelta`). Lines that use it are dropped when there is none |
| `{{SCOPE}}` | The npm or package scope, lowercase (`ticketbase`) |
| `{{MONTH}}` | Month and year the project was set up (`December 2026`) |
| `{{DATE}}` | ISO date the project was set up (`2026-12-12`) |
| `{{OWNER}}` | How rules refer to the person deciding: "the user" or "the owner" |
| `{{FULL: what goes here}}` | A full-dynamic slot. Written from the interview; never left in the result |
| `{{IF factor/choice}}` … `{{END}}` | Kept only when that pack is in the project. Lines that name a pack that isn't present otherwise go stale |
| `{{IF NOT factor/choice}}` … `{{END}}` | Kept only when that pack is not in the project: the fallback for what a pack would otherwise supply |

## Root AGENT.md section keys

The root `AGENT.md` is assembled from fragments in this order. Assembly writes each section's heading from this table; a fragment never carries it, and starts straight with its text. Base supplies some sections, `catalog/full/` templates supply the full ones, and a pack's `root/<key>.md` is appended to the section with that key. A section with nothing in it is left out.

| Key | Heading | Tier |
|---|---|---|
| `10-overview` | `# Project overview` | full |
| `20-words` | `## Words` | full |
| `30-surfaces` | `## Surfaces` | full, shaped by platform |
| `40-structure` | `## Structure` | partial (platform), entries full |
| `50-stack` | `# Stack` | partial seeds, full edits |
| `55-commands` | `# Commands` | partial (platform) |
| `57-studio` | `# Seeing and testing in Studio` | partial (platform/roblox) |
| `60-docs` | `# Docs` | base plus pack rules |
| `70-team` | `# How the team works` | base plus pack lines |
| `75-code-style` | `# Code style` | partial (language), for a language whose style has no `ProgrammingStyle.md` of its own |
| `80-cascade` | `# AGENT.md cascade: mandatory reading before any edit` | base |
| `90-git` | `# Git` | base |

A new key is added here first, numbered between the keys it sits between.

## Root CLAUDE.md fragments: `root-claude/<key>.md`, appended after the AGENT.md import

- A rule only Claude Code can follow, because it needs a tool only Claude Code has (Claude in Chrome), goes in the root `CLAUDE.md`, never in `AGENT.md`, where other agents would read a step they can't take.
- A pack's `root-claude/<key>.md` is appended to base's `CLAUDE.md`, after its `@AGENT.md` import and its pointer section, in key order. The key is `NN-<topic>`, numbered like the root `AGENT.md` keys (`90-images`).
- A fragment opens with its own `#` heading.

## Writing a pack

- Generalize from the source projects: replace product names, domains and systems with placeholders or `{{FULL: …}}` slots. Keep every rule and its one-line reason.
- A rule the owner set in one project and that holds anywhere stays, attributed as "(the owner's rule)" without the date.
- Facts only one project has (its tables, its systems, its budgets in numbers) become `{{FULL: …}}` slots with an example from the source in the slot text.
- Write rules in the source projects' voice: short sentences, the rule first, the reason after it in one sentence, tables for comparisons.
- No code comments in any example code.

## Fragments into pack files

`files/` copies a file whole, so a pack can't use it to add rules to a file another pack owns. Two pack parts do that instead, beside `files/` and `root/`:

```
<pack>/
  append/<path-from-project-root>/<section>.md   text placed into a file another pack copies
  rules.md                                       rules carried by files other packs copy
```

### append/

- The pack that owns a file marks where it may grow with `{{APPEND <section>}}` on its own line. `<section>` is lowercase kebab-case and names the topic, not the pack: `tenancy`, never `tenancy-multi`.
- `<pack>/append/<path>/<section>.md` replaces that marker. `append/backend/AGENT.md/tenancy.md` fills `{{APPEND tenancy}}` in `backend/AGENT.md`.
- When several packs fill one marker, their fragments go in pack order. A marker no pack fills is removed with its line. A fragment whose file isn't in the project is dropped.
- A fragment is written to read in place: it may continue the list the marker sits at the end of, then open headings of its own.
- Every choice of a factor fills the same markers (`tenancy/single` and `tenancy/multi` both answer `{{APPEND tenancy}}`), so the owning file reads right with any of them.

### rules.md

- A pack whose rules belong in files other packs own, like a language's code style that every side's `ProgrammingStyle.md` carries, writes them once in `<pack>/rules.md`, never in `files/`.
- A file that carries them has `{{RULES <factor>/<choice>}}` on its own line, replaced by the whole of that `rules.md`. The marker is removed when that pack isn't in the project.
- The carrying file never restates a rule from `rules.md`; it adds only what holds for its own side.
