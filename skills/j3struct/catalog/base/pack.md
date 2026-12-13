---
factor: base
choice: base
picked-when: Always
requires: []
excludes: []
sources: [LateNight-Stelta AGENT.md and Docs/, SteltaBrain AGENT.md and ONBOARDING.md, AdventureWorld CLAUDE.md, RobZ and Slash AGENTS.md]
---

What every project gets, whatever it is built on. These rules were the same, nearly word for word, in all five source projects (TicketBase, SteltaBrain, Adventure World, Slash, RobZ), so they are not decided per project. The docs shape is LateNight-Stelta's, the owner's pick: `AGENT.md` files plus a root `CLAUDE.md` pointer, and `Docs/` split into `initial/`, `decisions/`, `systems/`, `runbooks/`.

## Adds

- `CLAUDE.md`: points every agent at the `AGENT.md` chain. Packs append Claude-Code-only notes through `root-claude/`.
- `Docs/README.md`: where to start reading.
- `Docs/initial/README.md`: the index and shape of the founding decisions.
- Root `AGENT.md` sections `60-docs`, `70-team`, `80-cascade`, `90-git`.

## Full-dynamic slots

- `Docs/initial/README.md` → the table of initial decision files, one row per file the interview produced.

## Choices not taken

- `AGENTS.md` (plural, the Codex default) as the rule file name: the Roblox projects used it, the owner picked LateNight-Stelta's `AGENT.md`. A project can rename every file and the cascade text together if an agent that reads only `AGENTS.md` matters.
- A `CLAUDE.md` in every folder (Adventure World): agents other than Claude Code never read them, and a rule behind a pointer gets skipped.
- Lowercase `docs/` with design docs at its top level (Slash, RobZ): replaced by `Docs/initial/` and `Docs/decisions/`.
