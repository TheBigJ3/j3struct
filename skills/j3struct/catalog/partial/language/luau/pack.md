---
factor: language
choice: luau
picked-when: The project's code is written in Luau (a Roblox game, or Lune scripts)
requires: []
excludes: []
sources: [Slash AGENTS.md "Code style", RobZ AGENTS.md "Code style"]
---

How Luau is written: comments, control flow, names and types. Slash and RobZ had this section word for word, so it is the language's style, not either game's. It sits in the root `AGENT.md` as a "Code style" part of "How the team works", next to the comment rule it qualifies, because it applies to every Luau file wherever it lives.

## Adds

- Root `70-team` → "Code style": comments with the one-line exception, guard clauses not nesting, naming (`{system}{Action}{Context}`), types (`--!strict`, types live with their owner).

## Full-dynamic slots

None.

## Choices not taken

- TypeScript's absolute no-comments rule: both games kept one line for a hidden constraint or an engine quirk, because Roblox's quirks are often invisible in the code that works around them. The base comment rule names this exception.
- A `ProgrammingStyle.md` beside the code (LateNight-Stelta): a Luau project has one side, so the style sits in the root file every agent already reads.
- A central types folder for every type: Luau resolves types through `require`, so a type moved away from its owner only adds a hop.
