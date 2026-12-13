# J3Struct

J3Struct is an agent skill that starts new software projects. You describe the project to your coding agent: what it is, who uses it, what the plan is. The agent asks the questions it still needs, shows you the folder tree it intends to build, and after you approve, writes the structure and every rule file the project's future agents will read.

Those rule files are the point. Each folder that has rules gets an `AGENT.md`. Each side of the code gets a `ProgrammingStyle.md`. The founding decisions are written under `Docs/initial/`. Git and team rules go in the root. An agent working in the project later reads the chain of `AGENT.md` files from the root down to the file it is editing and follows every rule in it, so a project's conventions hold from the first commit.

The conventions come from five real projects: a web ticketing platform, its two predecessors, and two Roblox games. J3Struct is opinionated on purpose. If your conventions differ, fork it and change the catalog (see [Making it yours](#making-it-yours)).

It ships as [Agent Skills](https://agentskills.io) (`SKILL.md` files), so it works in Claude Code, Codex, Gemini CLI, Cursor, GitHub Copilot and other agents that read that format.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/TheBigJ3/j3struct/main/install.sh | bash
```

This installs two skills into `~/.agents/skills`, and into `~/.claude/skills` as well when `~/.claude` exists:

| Skill | What it does |
|---|---|
| `j3struct` | Starts a project, refreshes an existing one with newer conventions, or adds something new to the catalog |
| `j3struct-update` | Updates the installed skills to the latest commit on `main` and shows what changed |

`./install.sh --help` lists the options: `--agent claude|agents|all` and `--dir PATH` choose where to install, `--ref` pins a branch, tag or commit, and `--uninstall` removes both skills.

## Using it

In an empty folder, tell your agent something like "start a new project with J3Struct" and describe it. The skill then:

1. Interviews you. Your description answers most questions; it asks only what's left, a few at a time.
2. Proposes the folder tree, marks each file by tier (below), lists the choice it made for each decision, the setup commands it will run, and anything still unknown.
3. Waits for your go, then writes the files, fills in the project-specific parts from your answers, and runs setup (installing a Roblox toolchain, for example).
4. Reports what it built, which choices it made on its own (marked "Claude's pick, not confirmed" in the docs), and the open questions it wrote down.

It never commits, creates a remote or deploys unless you ask.

Two other modes:

- Refresh. In a project J3Struct built, ask it to refresh. It compares the project with the current catalog and shows each newer convention as a diff for you to accept or skip. It never touches text written for that project.
- Teach. Ask it to learn a new platform, language or rule. It decides which tier the rule belongs to and adds it to your J3Struct checkout.

## Updates

Installs follow `main`. When new conventions are pushed, ask your agent to "update J3Struct". The `j3struct-update` skill lists the commits since your install and reinstalls. Then refresh any project you want to bring up to date.

## How the catalog is organized

Everything J3Struct can write lives in `skills/j3struct/catalog/`, sorted by how much is decided before the project exists.

| Tier | Meaning | Folder |
|---|---|---|
| Base | The same in every project | `catalog/base/` |
| Partial dynamic | A fixed set of choices, picked by one question | `catalog/partial/<factor>/<choice>/` |
| Full dynamic | Many possible answers, specific to one project, written from the interview | `catalog/full/`, plus `{{FULL: …}}` slots inside other files |

Each choice is a pack: a folder with a `pack.md` explaining what it adds, when it applies, which parts are left for the interview, and which alternatives it didn't take. The sections below list every pack by type.

### Every project (base)

What all five source projects shared, nearly word for word:

- The `AGENT.md` cascade. Every file in the chain applies; when two rules conflict, the file read last wins.
- No code comments. Names and structure carry the meaning.
- Function names shaped `{system}{Action}{Context}` (`orderGetTotal`, `islandLoadChunk`), so a name in a stack trace finds one definition.
- Performant by default: built as fast as it can be without dropping requested features. Removing or changing a feature for speed needs the owner's approval.
- Docs only for what code can't show: decisions, requirements, how to operate a system, outside contracts. Never file lists, change summaries or per-feature READMEs.
- `Docs/initial/` for founding decisions, `Docs/decisions/` for later ones, `Docs/systems/` and `Docs/runbooks/` for behaviour and operations, and `Docs/local/` (kept out of git) for notes tied to one machine.
- The commit format `type(Scope): short title`, branch names, a warning before big changes, and no AI attribution in commits.

### Web projects

| Factor | Choices | What you get |
|---|---|---|
| `platform` | `web-monorepo` | npm workspaces and turbo: `backend/`, `shared/`, `apps/`, `packages/`, `infra/` |
| `language` | `typescript` | Naming, error catalogs, settings and type placement, shared by every TypeScript side |
| `backend` | `node-ts` | Node running TypeScript directly, Express, drizzle and Postgres, BullMQ. Self-registering routes and jobs, a per-request database round-trip budget, and the rules for running many containers at once |
| `frontend` | `react-vite` | React 19 with the compiler, Vite, Tailwind plus per-component `.css`, react-query, zustand. The component folder schema, display separate from logic, and the responsive, motion and interaction rules |
| `tenancy` | `single`, `multi` | Multi: tenant id first in every index, row-level security, every job carries the tenant |
| `public-packages` | `npm` | Rules for an SDK others install: few dependencies, real semver, logic in the core package |

### Roblox games

| Factor | Choices | What you get |
|---|---|---|
| `platform` | `roblox` | Rojo layout (`src/shared`, `src/server`, `src/client`), Blink networking, Lune tests, Wally, Aftman with Rojo and Lune pinned, setup, type-check and test scripts, and the composition roots. Also the Studio rules: agents check looks and play-test in local copies of the place, never in your live session, within an instance limit you set |
| `language` | `luau` | `--!strict`, guard clauses instead of nesting, naming, types kept with their owner, `--!native` only where measured |
| `roblox-core` | `standard` | Destructor (a maid), Signal, Value, StateMachine, Spring, Follower, Atomic, DataBuffer, Registry and Validate, with tests |
| `roblox-data` | `sessions` | A session-locked DataStore layer with codec, migrations and queue. Also a design doc for compressed, multi-key saves, for games that outgrow one key per player |
| `roblox-ui` | `library` | A UI library for screens built from Studio templates |
| `roblox-dev` | `cmdr` | An in-game dev and admin console |
| `roblox-performance` | `tiers` | Device performance tiers, distance tiers, frame budgets, and a checklist every new system answers |
| `roblox-character` | `replication` | The shared core of custom character replication, and a doc for the server and client parts |

### Design and art

| Factor | Choices | What you get |
|---|---|---|
| `ui-design` | `figma` | UI designed in Figma before it's built: three versions to choose from for big work, then components that match the code one to one. It asks for your Figma link. Web and Roblox parts are picked by platform |
| `models` | `blender-modeler` | A modeler role: reference sheets, building in Blender, standards, export to Roblox |
| `images` | `chatgpt` | Generated image assets. The steps go in a local doc that never enters git |
| `image-tool` | `cli`, `chrome` | CLI: OpenAI's image API from the shell. Chrome: your logged-in ChatGPT through the Claude in Chrome extension |

### Project setup

| Factor | Choices | What you get |
|---|---|---|
| `porting` | `from-project` | For a project that takes code from an older one: read the original before rewriting, and a doc of what's carried over, fixed and dropped |
| `external` | `not-owned-yet` | When domains or accounts aren't final: agents stop and ask before deploying, registering or publishing anything |

### Written for each project (full dynamic)

Templates in `catalog/full/` that the interview fills: the project overview, a glossary of the words the project uses and the words it bans, the table of surfaces (each site, app or game place and who uses it), the stack, the founding decision files, open questions, and a local-development runbook.

## Making it yours

Fork the repo, then point the installer at your fork:

```bash
curl -fsSL https://raw.githubusercontent.com/you/j3struct/main/install.sh | J3STRUCT_REPO=you/j3struct bash
```

To work on the catalog with your edits applied immediately, link the installed skills to your checkout:

```bash
./install.sh --from ~/path/to/j3struct --link
```

`skills/j3struct/references/catalog-format.md` defines the pack format and placeholders. `AGENT.md` holds the rules for changing the catalog. A new choice for an existing question is a sibling folder (`platform/expo-mobile/` beside `platform/web-monorepo/`). A new question also needs a row in `skills/j3struct/references/interview.md`.

## Repository layout

```
install.sh                       installs, updates, links and removes the skills
skills/j3struct/SKILL.md         the skill's modes and steps
skills/j3struct/references/      catalog format, interview questions, assembly steps
skills/j3struct/catalog/         base, partial and full packs
skills/j3struct-update/SKILL.md  updates the installed skills
```
