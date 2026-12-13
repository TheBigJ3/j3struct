---
factor: roblox-dev
choice: cmdr
picked-when: The game wants an in-game dev and admin console (test tools, kick, ban) from the start
requires: [platform/roblox, language/luau, roblox-core/standard]
excludes: []
sources: [Slash src/server/Dev/, src/client/Controllers/DevController.luau, src/server/Services/DevService.luau, src/shared/Dev/DevConfig.luau, docs/guides/dev-tools.md; RobZ the same files (set up from Slash)]
---

The Cmdr console both games use for test tools and moderation. Slash and RobZ had the same `DevService`, `DevController`, `DevConfig`, allow list, folder split (`Commands/Dev/` for `$` tools, `Commands/Admin/` for the rest), `help` command and `src/server/Dev/AGENTS.md`; what differed was only which game systems each wired in. RobZ's copy is newer (the console-ready handshake that fixes the client requiring Cmdr before it has replicated), so it is the base. The games passed every controller a tool needed straight into `devStartController(...)`; here a game passes a list of start functions instead, so the controller and service stay free of game code. The platform pack already carries the rules that the server decides who is authorized and that new commands are proposed first (`src/server/AGENT.md`); this pack adds the code and the folder's own rules.

## Adds

- `src/server/Services/DevService.luau`: registers every command and type in `src/server/Dev/`, checks authorization before every run, warns about a command in the wrong folder, marks players with `DevAuthorized`, then runs the game's server tool starts. Started from `Main.server.luau` as `DevService.devStartService()` (optionally with a list of tool start functions).
- `src/client/Controllers/DevController.luau`: waits for the console-ready attribute, sets the console key, checks client-only commands, shows the console only to authorized players and starts the client tools once they are. Started from `Main.client.luau` as `DevController.devStartController()`.
- `src/shared/Dev/DevConfig.luau`: the `$` prefix, folder names, attribute names, console key.
- `src/server/Dev/DevAllowList.luau`: user ids allowed live (empty; the place's owner and everyone in Studio are always allowed).
- `src/server/Dev/Types/DevTypes.luau`: `switch` and `banLength`.
- `src/server/Dev/Commands/Admin/`: `help`, `kick`, `ban` (Roblox's `Players:BanAsync`).
- `src/server/Dev/AGENT.md`: command and tool rules.
- `Docs/runbooks/dev-tools.md`: opening the console, the commands, adding a command, troubleshooting.

## Full-dynamic slots

- `Docs/runbooks/dev-tools.md` → the commands table: one row per command the game adds at setup (usually none yet).
- `src/server/Dev/DevAllowList.luau` → `USER_IDS`: not a slot in the file (code must type-check as shipped). Ask the owner for the user ids of anyone besides the place's owner who runs commands in live servers, and add them after the files are written.

## Choices not taken

- Slash's and RobZ's game commands (`give`, `givecase`, `$dummies`, `$round`, `$device`, `$shake`, …) and `Dev/Tools/`: each drives one game's systems.
- RobZ's `RegistryTypes` (console types for items, blocks, placeables, tools): built on RobZ's registries. A game with `roblox-core/standard`'s `Registry` writes its own the same way, which the AGENT.md rule asks for.
- Slash's kick history in saved data (`Moderation.Kicks`): it needs the data layer's paths; a game with `roblox-data/sessions` can add it to `kickServer.luau`.
- Slash's `DevConfig.MAPS_ATTRIBUTE` and RobZ's attribute-free version: map names are Slash's content.
- Cmdr's built-in commands: both games left them unregistered so every command is one someone chose.
- Another console (Adonis, HD Admin, a custom one): both games use Cmdr.
