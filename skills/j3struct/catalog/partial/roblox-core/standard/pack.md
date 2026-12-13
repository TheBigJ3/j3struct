---
factor: roblox-core
choice: standard
picked-when: The project is a Roblox game that uses the owner's shared building blocks (cleanup, events, state machines, springs, transactions, content registries, byte buffers, client-value checks)
requires: [platform/roblox, language/luau]
excludes: []
sources: [Slash src/shared/Core/ and its AGENTS.md; RobZ src/shared/Core/ (adds Atomic, DataBuffer, Registry, Validate), its AGENTS.md, tests/core/, tests/data/dataBuffer.test.luau, docs/systems/atomic.md, docs/systems/registry.md, docs/atomic-layer.md]
---

The building blocks every system in the owner's Roblox games uses, as real code. RobZ was set up from Slash, and the six modules both have (`Destructor`, the owner's "maid"; `Signal`; `Value`; `StateMachine`; `Spring`; `Follower`) are byte-identical in the two games, so they are not game code. RobZ added four that hold no game logic either: `Atomic` (all-or-nothing transactions with a dupe-catching ledger), `DataBuffer` (the byte writer and reader under compact saves and wire formats), `Registry` (content that is one file per entry) and `Validate` (checks for values a client sent). They sit in Core rather than a data pack because each is useful without saving anything: `Atomic` guards any inventory or money move, `Validate` is the one shared validation module `src/server/AGENT.md` asks for, `Registry` is how "content is one file per entry" gets loaded. Every module is RobZ's copy, the newest, with function-description comments removed and the two hidden-constraint comments kept. The pack also ships the composition roots, `Main.server.luau` and `Main.client.luau`, because every other Roblox pack that needs starting requires this one; each pack's start lines sit in an `{{IF}}` block.

## Adds

- `src/shared/Core/`: `Atomic`, `DataBuffer`, `Destructor`, `Follower`, `Registry`, `Signal`, `Spring`, `StateMachine`, `Validate`, `Value`.
- `src/shared/Core/AGENT.md`: no game logic, no requires outside Core; the rule for each module (one Destructor per object, transitions only, listeners don't yield, closed-form springs never stepped, everything that moves value inside `atomicRun`, client values through `Validate`, content through a registry wrapper, bytes through `DataBuffer`).
- `tests/core/`: `core.test.luau` (Signal, Value, Destructor, StateMachine, Spring, Follower), `atomic.test.luau`, `registry.test.luau` with `fixtures/registry/`, `validate.test.luau`, `dataBuffer.test.luau`.
- `Docs/systems/atomic.md`: transactions, custom methods, the ledger, request IDs, pitfalls, tests.
- `Docs/systems/registry.md`: ids, a file per thing, loading order, refused files, lookups.

## Full-dynamic slots

None. Platform `root/40-structure.md` names these modules when this pack is present.

## Choices not taken

- Slash's Core without RobZ's four additions: `Atomic`, `DataBuffer`, `Registry` and `Validate` depend only on Core and cost nothing when unused, so one Core serves every game.
- A separate pack for `Atomic` and `DataBuffer` beside the data layer: both are used without saves (inventory moves, replay and wire codecs), so they stay in Core.
- RobZ's per-kind registry wrappers (`ItemRegistry`, `BlockRegistry`, definitions): they hold that game's content rules. `Docs/systems/registry.md` says how a game writes its own.
- RobZ's `tests/economy/` randomized test across every system's Atomic methods: it exercises that game's containers; `Docs/systems/atomic.md` → Testing asks each game for its own.
- Shipping the composition roots (`Main.server.luau`, `Main.client.luau`) here: every game needs them, with or without Core, so `platform/roblox` ships them (the owner's pick, December 2026).
- Other systems both games have (the camera controller with its shake handlers, the input controller, loading, avatars, Slash's `PacketService`): not compared file by file here; each is a candidate for its own `roblox-<area>` pack once its game-specific parts are separated.
