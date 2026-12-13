@AGENT.md

# Conventions live in AGENT.md

This repo keeps its rules in `AGENT.md` files so every coding agent reads the same ones. This file only tells you how to find them.

- Before creating or editing any file, read the whole chain of `AGENT.md` files from the repository root down to that file's own folder. Root first, deepest last. Folders without an `AGENT.md` drop out of the chain.
- Every file in the chain applies: follow every rule in all of them, not only the deepest one's. When two rules conflict, the rule in the file read last wins.
{{IF language/typescript}}- Also read the side's `ProgrammingStyle.md`: {{FULL: which ProgrammingStyle.md covers which workspaces, e.g. "`backend/ProgrammingStyle.md` for `backend/` and `shared/`, `apps/ProgrammingStyle.md` for `apps/` and `packages/`"}}.
{{END}}{{IF backend/node-ts}}- Before any backend change, also read `backend/Scaling.md`.
{{END}}- Before changing how a system works, read its decision in `Docs/`. If your change contradicts one, stop and ask.
- Never assume what an `AGENT.md` says. If you have not read it, you do not know the convention.
