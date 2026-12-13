# src/server/Dev

Test tooling behind the Cmdr console (`DevConfig.ACTIVATION_KEY` in `src/shared/Dev/DevConfig.luau`). How to use it: `Docs/runbooks/dev-tools.md`.

- A command is a definition module (`name.luau`) plus, if it runs on the server, `nameServer.luau` beside it. Definitions replicate to clients, so they must not require server code; a `ClientRun` reaches client tools through `LocalPlayer.PlayerScripts`, which `DevController` has already started.
- Debugging and testing tools go in `Commands/Dev/` and start with `$` (`DevConfig.TOOL_PREFIX`); admin and any other commands go in `Commands/Admin/` without it. `DevService` warns about a name in the wrong folder. Commands register automatically at startup; there is no enable switch. Cmdr's built-in commands are deliberately not registered.
- New commands are proposed to {{OWNER}} first.
- Argument types are registered in `Types/`: an argument naming game content gets a console type that autocompletes from that content and refuses a name it doesn't hold, never a plain string.
- Authorization is decided on the server (`DevService.devIsAuthorized`; anyone in Studio, the place's owner and `DevAllowList` user ids live). The client's `DevAuthorized` attribute only hides the console; never use it to allow anything.
- A system's tools live in `src/server/Dev/Tools/<System>DevTools.luau` and `src/client/Dev/Tools/<System>DevTools.luau`, each exporting `{system}DevStartTools(...)`. They start only through the list `Main.server.luau` passes to `devStartService` and `Main.client.luau` passes to `devStartController`; the client list runs only once the player is authorized.
- A tool does nothing visible until its command runs: no building, spawning or firing at startup. Anything a client can trigger re-checks `DevService.devIsAuthorized` (or the `isAllowed` callback it was given) on the server.
