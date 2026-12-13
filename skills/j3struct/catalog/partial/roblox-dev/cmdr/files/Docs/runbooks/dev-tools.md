# Dev tools

How to use the test and admin commands in the [Cmdr](https://github.com/evaera/Cmdr) console (Wally, `evaera/cmdr`, pinned in `wally.toml`). Cmdr's built-in commands aren't registered. Adding a command or a tool: `src/server/Dev/AGENT.md`.

## Prerequisites

- **Who can use it:** everyone in Studio; in live servers the place's owner and the user ids in `src/server/Dev/DevAllowList.luau`. The server checks `DevService.devIsAuthorized` on every command, and the client checks client-only ones. Others never see the console (hidden by the `DevAuthorized` attribute).
- `wally install` has been run, so `ServerScriptService.Packages.Cmdr` exists.
- Nothing runs until a command asks. The only things set up in advance are invisible script hooks a system's tools may create for the command bar (a `BindableEvent` in `ServerStorage` or `PlayerScripts`, named `<System>Dev`), and on clients only for authorized players.

## Steps

1. Press the console key (`DevConfig.ACTIVATION_KEY` in `src/shared/Dev/DevConfig.luau`) to open the console.
2. Type `help` for every command (`help <command>` shows what each argument takes). Dev tools start with `$`; admin commands have plain names.
3. Run a command from the table below, or one a system added (its own doc names it).

| Command | Runs on | Does |
|---|---|---|
| `help [command]` | client | every command, dev tools first, with its arguments; with a command, what each argument takes |
| `kick <player> <reason>` | server | kicks a player from this server; the reason is shown to them. You can't kick yourself |
| `ban <player> <length> <reason>` | server | bans through Roblox's ban system (`Players:BanAsync`): every server, their alt accounts too. `player` autocompletes names here, takes any username, or `#userId` for someone on another server or offline; `length` is `perm` or a duration (`30m`, `1d`, `2w`); the reason (up to `MAX_REASON` characters, `src/server/Dev/Commands/Admin/banServer.luau`) is shown when they try to join, and the private reason records the moderator. Unban from the Creator Dashboard. You can't ban yourself |
{{FULL: one row per command this game adds at setup, or drop this line}}

4. **Check:** the console prints the command's answer; a refused command prints why (`You don't have access to commands.` when not authorized).

## Adding a command

1. Propose it to {{OWNER}} first.
2. Write `src/server/Dev/Commands/Dev/$name.luau` (a dev tool) or `Commands/Admin/name.luau` (anything else): `Name`, `Description`, `Args`, and `ClientRun` if it runs on the client.
3. If it runs on the server, write `nameServer.luau` beside it: a function `(context, ...args) -> string`.
4. A new argument type goes in `src/server/Dev/Types/DevTypes.luau`.
5. Restart the play session; `DevService` registers it at startup. **Check:** `help` lists it, with no folder warning in the output.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `error requiring "./Util": could not resolve child component` from `CmdrClient` | the client required Cmdr before its whole tree had replicated | `DevController` waits for `DevConfig.CONSOLE_READY_ATTRIBUTE`, which `DevService` sets on `CmdrClient` once everything is registered; keep both |
| The console key does nothing | not authorized, or Cmdr isn't installed | check the player's `DevAuthorized` attribute; in a live server add the user id to `src/server/Dev/DevAllowList.luau`; run `wally install` and restart the Rojo sync |
| A warning that a command is in the wrong folder | a `$` name in `Commands/Admin/`, or a plain name in `Commands/Dev/` | move or rename it (`src/server/Dev/AGENT.md`) |
| A new command isn't listed | its definition requires server code, or the server half's name doesn't match | definitions require only shared code; the server half is the definition's name plus `Server` |
| The console can't be opened on a phone | no on-screen button exists | test on desktop or in Studio's device emulator with a keyboard |

Not built: `unban` (unban from the Creator Dashboard), kicking across servers, a kick history, opening the console on phones.
