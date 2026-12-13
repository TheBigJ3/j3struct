---
factor: roblox-character
choice: replication
picked-when: The game replicates characters with its own code instead of Roblox's (many players, lag-compensated hits, or bodies the server must check)
requires: [platform/roblox, language/luau, roblox-core/standard]
excludes: []
sources: [Slash src/shared/Character/, src/server/Character/, docs/systems/character.md; RobZ the same (set up from Slash), its CharacterCodec with 24-bit axes]
---

The replication core both games share: clients own their movement within the server's checks, the server keeps a history of every body, and everyone else sees remote bodies placed from compact unreliable snapshots. Slash and RobZ had the same flow, side channels, validation and adaptive delay, and `CharacterHistory` byte for byte; their services and controllers are tied to each game's rig (R6 movement with R15 avatars vs one shared R15 avatar), spawns (zones vs islands), deaths and world checks, so those ship as rules in `Docs/systems/character.md` for the game to write, not as code. The pure part ships as code: the snapshot codec (RobZ's, the newer one with 24 bits per axis), the history ring buffer and the config, with both games' tests.

## Adds

- `src/shared/Character/CharacterCodec.luau`: snapshot packing, quantization, sequence comparison.
- `src/shared/Character/CharacterConfig.luau`: rates, world extent and precision, validation speeds and slack, history length, interpolation, `Flag` bits.
- `src/server/Character/CharacterHistory.luau`: per-subject ring buffer, `characterSampleAt`, flag and sample windows.
- `src/shared/Character/AGENT.md`: the wire format is a protocol, the world cube, root positions, server time.
- `tests/character/characterCodec.test.luau`, `tests/character/characterHistory.test.luau`.
- `Docs/systems/character.md`: how the system works end to end (bodies, spawning, wire format, validation, remote bodies, pitfalls), with the service and controllers marked not built.

## Full-dynamic slots

- `Docs/systems/character.md` → the remote-body module, which rig bodies use, and the world checks this game adds (asked with the game's movement: who moves, which avatars, what blocks movement).

## Choices not taken

- `CharacterService`, `CharacterController` and the remote-body controller as code: 300 to 600 lines each in both games, built around each game's rig, spawn provider, deaths, avatars and Blink events.
- Slash's movement extras (slides, jump pads, slow fall, crouch, ragdolls) and RobZ's held items, wall sweep (`CharacterMotion`, `CharacterWorld`) and avatar rigs: game content.
- Slash's 16-bit axes: RobZ's 24-bit codec replaced them so a larger world fits at the same precision.
- Roblox's own character replication: the default for a game that doesn't pick this pack; nothing here is needed then.
