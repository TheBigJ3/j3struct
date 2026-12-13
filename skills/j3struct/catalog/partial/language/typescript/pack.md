---
factor: language
choice: typescript
picked-when: The project's own code is TypeScript, on any side
requires: []
excludes: []
sources: [LateNight-Stelta backend/ProgrammingStyle.md and apps/ProgrammingStyle.md, SteltaBrain backend/ProgrammingStyle.md, AdventureWorld backend/.claude/ProgrammingStyle.md]
---

The code style every TypeScript side shares: naming, comments, catalogs, settings, where types live, and erasable-only syntax. In every source the backend's and the frontend's `ProgrammingStyle.md` set these same norms ("the frontend doesn't get a looser version of them"), each in its own copy. Here they are written once, in `rules.md`, and each side's `ProgrammingStyle.md` carries them through `{{RULES language/typescript}}` (`catalog-format.md`, "Fragments into pack files"), so a project with only a backend or only a frontend still gets them, in the file that side always reads.

## Adds

- `rules.md` (not copied on its own): the sections "Naming", "Comments", "Catalogs", "Settings", "Types" and "Erasable TypeScript only". Spliced into:
  - `backend/ProgrammingStyle.md` (`backend/node-ts`), right after "Before editing";
  - `apps/ProgrammingStyle.md` (`frontend/react-vite`), which must carry the same marker and then add only frontend rules (hooks naming, the `HTTP`-less error catalog fields, component types in `logic/types.ts`).

"Existing code that predates these rules is not a precedent" and the bare "no code comments of any kind" are not here: base's `70-team` already holds both for every language. `rules.md` adds only what the TypeScript form of each means.

## Full-dynamic slots

None. Examples in `rules.md` use neutral systems (`user`, `account`).

## Choices not taken

- A one-line comment allowed "when something genuinely isn't obvious" (Adventure World, SteltaBrain): the owner dropped it in LateNight-Stelta for no comments at all.
- "pascalCase" for variables (the older projects' word): the rule always meant camelCase; written as camelCase.
- Error catalogs in `backend/types/native/<system>/errors.ts` (Adventure World, SteltaBrain): moved to `shared/` once codes became public. The location is the backend pack's rule; `rules.md` keeps only the shape.
- TypeScript `enum`: not erasable, so Node's type stripping can't run it. `as const` lists replace it.
