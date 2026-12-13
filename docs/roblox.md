# Roblox games

[Back to README](../README.md)

| Factor | Choices | What you get |
|---|---|---|
| `platform` | `roblox` | The Rojo layout, Blink networking, Lune tests, Wally, Aftman with Rojo and Lune pinned, setup, type-check and test scripts, `Main` composition roots, and the Studio rules |
| `language` | `luau` | `--!strict`, guard clauses, naming, type placement, `--!native` only where measured |
| `roblox-core` | `standard` | Destructor (a maid), Signal, Value, StateMachine, Spring, Follower, Atomic, DataBuffer, Registry, Validate |
| `roblox-data` | `sessions` | A session-locked DataStore layer, and a design doc for compressed multi-key saves |
| `roblox-ui` | `library` | A UI library for screens built from Studio templates |
| `roblox-dev` | `cmdr` | An in-game dev and admin console |
| `roblox-performance` | `tiers` | Device and distance tiers, frame budgets, and a checklist for every new system |
| `roblox-character` | `replication` | The shared core of custom character replication |

Everything after `language` is optional, asked one question each. The modules come with Lune tests.

## Layout

`src/shared` runs identically on both sides, `src/server` is the authority, `src/client` is presentation. Each system has its config and pure logic in `src/shared/<System>/`, a `<System>Service` on the server, a `<System>Controller` on the client, and a doc in `Docs/systems/`.

## Setup

After the files are written, setup trusts and installs the pinned tools through Aftman, fetches packages, generates the networking with Blink, builds the sourcemap, then runs the type check and the tests.

## Studio rules

- Before setup, the agent asks how many Studio instances the machine can run at once, and never opens more.
- To see how something looks, it opens a local copy: the place downloaded from Roblox when the result depends on the place, or a baseplate with the lighting and other look-changing settings copied over. It serves the project into that copy on its own Rojo port and screenshots it there.
- Play-tests run in a fresh copy each time.
- The live Studio session is touched only when the task is about it, and the agent says so first.
- Copies are deleted when done. Studio itself is never downloaded per instance; any separate copy comes from the installed app into one cache, and old versions are removed.

## Data

The `sessions` layer locks each player's save to one server, migrates old saves, and queues writes. Games that need more (a world saved apart from its owner, items moving between saves, saves near Roblox's size limit) get a design doc for compressed buffer saves written in groups through a commit record, so a crash loses recent progress but never duplicates an item.
