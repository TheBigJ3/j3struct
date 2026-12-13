# How it works

[Back to README](../README.md)

## Three tiers

Everything J3Struct can write lives in `skills/j3struct/catalog/`, sorted by how much is decided before the project exists.

| Tier | Meaning | Folder |
|---|---|---|
| Base | The same in every project | `catalog/base/` |
| Partial dynamic | A fixed set of choices, picked by one question | `catalog/partial/<factor>/<choice>/` |
| Full dynamic | Many possible answers, specific to one project, written from the interview | `catalog/full/`, plus `{{FULL: …}}` slots in other files |

For example, "which platform?" is partial: the answer is `web-monorepo` or `roblox`, and each answer brings a fixed set of files. The project's glossary is full: no two projects share one.

## Packs

Base and every choice of every partial factor is a pack: a folder holding

- `pack.md`: what it adds, when it applies, which parts the interview fills, and the alternatives it didn't take;
- `files/`: files copied into the project;
- `root/`: sections merged into the project's root `AGENT.md`.

Packs can also add text to a file another pack owns, carry shared rules into several files, and list setup commands. The format is in `skills/j3struct/references/catalog-format.md`.

## The cascade

Every project J3Struct builds keeps its rules in `AGENT.md` files, with a root `CLAUDE.md` pointing Claude Code at them. Before editing a file, an agent reads every `AGENT.md` from the repository root down to that file's folder. Every file in that chain applies. When two rules conflict, the one in the file read last wins.

Folders get an `AGENT.md` only when they have rules of their own, and those files hold rules, never a description of what's in the folder.

## Where the conventions came from

Five projects: a web ticketing platform, the two projects before it, and two Roblox games. A rule that all five shared went into base. A rule that depended on one choice went into that choice's pack. Facts about one product became slots for the interview to fill.
