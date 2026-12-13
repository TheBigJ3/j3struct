---
factor: platform
choice: roblox
picked-when: The project is a Roblox game, with code on disk synced into Studio
requires: [language/luau]
excludes: []
sources: [Slash AGENTS.md, src/*/AGENTS.md, network/, tests/, assets/, docs/AGENTS.md, scripts/; RobZ the same files (set up from Slash)]
---

A Rojo game split by who runs the code: `src/shared` for what both sides run identically, `src/server` as the authority, `src/client` as presentation, with Blink generating every message between them. Slash and RobZ had this layout, these folder rules and these scripts nearly word for word, so they are the platform, not either game. Every system gets the same four places (shared logic, a Service, a Controller, a system doc), so an agent finds any system without searching. Docs follow the base shape: Slash's and RobZ's `docs/systems/` became `Docs/systems/`, their design docs `Docs/initial/`, their guides `Docs/runbooks/`.

## Adds

- `src/server/Main.server.luau`, `src/client/Main.client.luau`: the composition roots, in every Roblox game (the owner's pick, December 2026). Each `roblox-*` pack that has a service or controller adds its start lines through an `{{IF}}` block here, in dependency order; the game adds its own services as it builds them.
- `src/shared/AGENT.md`: identical on both sides, no side effects on require, visible to exploiters.
- `src/server/AGENT.md`: authority, composition root, every client event hostile, replicate decisions not results, the data layer, dev tooling.
- `src/client/AGENT.md`: presentation, composition root, never authoritative, local overrides, performance tiers.
- `network/AGENT.md` and `network/net.blink`: Blink as the one source of every message; packs add their events through `{{APPEND events}}`.
- `tests/AGENT.md` and `tests/loader.luau`: Lune unit tests for pure code, and the loader that runs game modules outside Roblox.
- `assets/AGENT.md`: category folders, one folder per asset named as the code names it.
- `scripts/setup.sh`, `scripts/check.sh`, `scripts/test.sh`: install the toolchain, type-check, run the tests.
- `aftman.toml`, `wally.toml`, `default.project.json`, `.gitignore`.
- Root `40-structure`: the layout table, the Systems layout and the rules every system follows.
- Root `50-stack`: Rojo, Wally, Aftman, Blink, luau-lsp, Lune, Cmdr.
- Root `55-commands`: setup, sync, networking, type-check, tests.
- Root `57-studio` and `Docs/runbooks/studio-copies.md`: seeing and play-testing in local copies of the place, never the live session; the instance limit; cleaning up copies; one shared cache of Studio (the owner's rule).
- Root `60-docs`: docs rules the games had beyond the base: what counts as tuning, numbers that may stay, no history, "Not built: …", asset READMEs, the shape of a system doc and a runbook.

## Full-dynamic slots

- `assets/AGENT.md` → the category table: which categories this game's art falls into (asked with the game's content).
- Root `40-structure` → other top-level folders, what lives only in the place, the `Core/` building blocks, and the project's own rules every system follows (RobZ: performance first, one atomic layer).
- Root `50-stack` → stack additions beyond the base set.
- Root `57-studio` → the Studio instance limit (asked in the interview, Q20), what besides lighting changes the look, how old the base copy may get.
- `Docs/runbooks/studio-copies.md` → the place id and how the place is downloaded.

## Setup

Run once the files are written and the owner has said go, in the project root. Each must succeed before the next:

1. `aftman trust <owner/tool>` for each tool in `aftman.toml` that `~/.aftman/trusted.txt` doesn't list yet (`rojo-rbx/rojo`, `lune-org/lune`, `JohnnyMorganz/luau-lsp`, `UpliftGames/wally`). Name them in the proposal: trusting a tool lets it run on this machine.
2. `./scripts/setup.sh`: Rojo, Lune, luau-lsp and Wally through Aftman, and Blink.
3. `rojo --version` and `lune --version`: both answer with the pinned versions.
4. `wally install`
5. `mkdir -p src/server/Net src/client/Net && ./tools/bin/blink network/net`: generates the networking (Blink asks y/n for a missing output folder and hangs outside a terminal, hence the `mkdir`).
6. `rojo sourcemap default.project.json -o sourcemap.json`
7. `./scripts/check.sh` and `./scripts/test.sh`

## Choices not taken

- Roblox's own character replication off (`Players.CharacterAutoLoads = false`): both games replicate characters with their own code, but that is a game's decision, not the platform's.
- `Packages` in `ReplicatedStorage`: both games map it to `ServerScriptService` because Cmdr is their only package. A game whose client requires a package moves it.
- Core modules, the data layer, the dev console, the UI library, performance tiers and character replication: separate `roblox-*` packs, each optional.
- Hand-written RemoteEvents or another networking library (Zap, ByteNet): both games use Blink.
- A UI library, screens and the UI designer's role, and the modeler pipeline: separate packs.
