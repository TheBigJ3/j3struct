# J3Struct

J3Struct is a skill that sets up the owner's projects: it interviews the owner, then builds the folder structure and rule files from a catalog of their conventions. It ships as Agent Skills (`skills/*/SKILL.md`), so any coding agent that reads them can use it, and installs update from this repo's `main`.

# Rules for this repo

- **The catalog is the product.** `skills/j3struct/catalog/` holds every file J3Struct can write. Its format is `skills/j3struct/references/catalog-format.md`; read it before adding or changing a pack, and change it in the same commit when the format changes.
- **Three tiers, by the owner's definitions.** Base: the same in every project. Partial dynamic: a fixed set of choices picked by one decision factor, one folder per choice. Full dynamic: many possible answers, scoped to one project, written from the interview. A rule goes in the lowest tier it holds for.
- **One source per rule.** A rule two packs both need lives in the pack they both require, or in base. Never copy it.
- **Generalize from real projects.** A pack comes from a project the owner built, named in its `sources:`. Product facts become `{{FULL: …}}` slots with the original as an example; the rule and its reason stay.
- **Every new factor or choice** gets its question in `skills/j3struct/references/interview.md` and its row on its type's page in `docs/`, in the same commit.
- **The catalog's own files follow the rules they teach:** rules only in `AGENT.md` files, no code comments in examples, the owner's voice (rule first, reason in one sentence).
- **A push to `main` is a release.** Every install that updates gets it. Push only when the owner asks.

# Git

Same commit and branch format as the projects J3Struct builds (`skills/j3struct/catalog/base/root/90-git.md`), with `Scope` naming the pack or skill (`backend/node-ts`, `install`, `j3struct-update`). No Claude attribution.
