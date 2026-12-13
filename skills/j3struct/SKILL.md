---
name: j3struct
description: Sets up a new project's folder structure and its rule files (AGENT.md cascade, ProgrammingStyle, Docs/initial decisions, git and team rules) from the owner's conventions, after interviewing them about what the project is, who its customers are and what the plan is. Also refreshes an existing J3Struct project with newer conventions, and adds new platforms, languages or rules to the J3Struct catalog. Use when starting a project, scaffolding a repo, "set up the structure", "bring over my rules", or when the user says J3Struct.
compatibility: Any coding agent that reads Agent Skills (SKILL.md). Needs file write access to the target folder.
metadata:
  j3struct-repo: "TheBigJ3/j3struct"
---

# J3Struct

Builds a project's structure the way the owner always does: interview first, then a folder tree and rule files assembled from a catalog of the owner's conventions.

The catalog sorts everything by how much is decided in advance:

| Tier | Means | Where |
|---|---|---|
| **Base** | Same in every project | `catalog/base/` |
| **Partial dynamic** | A fixed set of choices, picked by one decision factor | `catalog/partial/<factor>/<choice>/` |
| **Full dynamic** | Many possible answers, scoped to this project, written from the interview | `catalog/full/`, and `{{FULL: …}}` slots inside packs |

Paths below are relative to this skill's folder.

## Pick the mode

- **New project** (the default): an empty or near-empty folder, or the owner describing something they want to start.
- **Refresh**: the folder has a `.j3struct.json` and the owner wants newer conventions. Follow `references/assembly.md` → "Refreshing an existing project".
- **Teach**: the owner wants J3Struct to learn a new platform, language, tool or rule. Follow `references/assembly.md` → "Teaching J3Struct something new".

## New project

1. **Read** `references/catalog-format.md`, `references/interview.md` and `references/assembly.md`, each whole. Then list `catalog/partial/*/*/pack.md` and read the frontmatter of each, so you know every choice that exists.
2. **Interview** the owner by `references/interview.md`. Let them explain the project first; ask only what's still open.
3. **Propose**: the tree, each file's tier, the choice per factor, the setup commands that will run, and the unknown slots. Wait for the owner's go.
4. **Read the picked packs** whole: every `pack.md`, every file under `files/`, `root/`, `root-claude/` and any fragment folders.
5. **Assemble** by `references/assembly.md`, steps 1–13. Step 13 runs the packs' setup commands (installing the Roblox toolchain, for example).
6. **Report**: what was created (the tree), the choices made, every "Claude's pick, not confirmed", and the open questions. Don't commit or create a remote unless the owner asks.

## Rules

- The owner decides. Recommend, then ask. Never fill a full-dynamic slot with an invented fact.
- The files J3Struct writes follow the rules they contain: no code comments, rules only in `AGENT.md` files, docs only where an agent can't learn it from the code.
- If a factor's answer has no pack yet (a new platform or language), say so, build that part from the closest pack and the interview, and offer to teach it to J3Struct afterwards.
- To check for a newer J3Struct, use the `j3struct-update` skill.
