---
factor: roblox-data
choice: sessions
picked-when: The Roblox game saves player data
requires: [platform/roblox, language/luau, roblox-core/standard]
excludes: []
sources: [Slash src/server/Data/, src/shared/Data/, their AGENTS.md, src/server/Services/DataService.luau, src/client/Controllers/DataController.luau, tests/data/, docs/systems/data.md; RobZ src/server/Data/, its AGENTS.md, docs/systems/data.md, docs/atomic-layer.md (as a doc only)]
---

Slash's data layer as real code: one session-locked key per player, every write an `UpdateAsync` transform that checks the lock, versioned migrations, validation that keeps unsaveable values out (the rollback exploit), mail for grants across servers, shared keys, ordered-store mirrors, receipts granted once, and moderation reads, rollbacks and wipes. The saved shape is the game's: `DataConfig.TEMPLATE` ships holding only the keys the layer itself needs (receipts, Robux spent, opened mail), and the game adds its own keys and the rows of the Shape table in `Docs/systems/data.md`. Slash sent `Public.Table` through its own budgeted packet system; here it is one reliable Blink event, `DataTable`, so the pack ships `network/net.blink` with that event. RobZ's layer (compressed buffers, documents with sections, group commits) is too tied to its islands to copy, so it ships as `Docs/systems/data-compressed.md`: how it works and its rules, for the game that needs it.

## Adds

- `src/shared/Data/`: `DataCodec`, `DataLayout`, `DataPath`, `DataTree`, `DataValidate`, `DataWatch`, and `AGENT.md`.
- `src/server/Data/`: `DataConfig`, `DataMail`, `DataMemoryStore`, `DataMigrate`, `DataObject`, `DataQueue`, `DataSession`, and `AGENT.md`. `Migrations/` appears with the first `V2.luau`.
- `src/server/Services/DataService.luau` and `src/client/Controllers/DataController.luau`, started from the composition roots (`roblox-core/standard`) with `Net`.
- `network/net.blink`: the Blink options and the `DataTable` event.
- `tests/data/`: `dataCodec`, `dataMail`, `dataMigrate`, `dataSession`, `dataValidate`.
- `Docs/systems/data.md`: sections, lifecycle, locking, mail, shared keys, ordered stores, migrations, rollback exploits, API, network, Studio, pitfalls, tests.
- `Docs/systems/data-compressed.md`: RobZ's compressed, multi-key layer as a design to build: when to use it, its decisions (unconfirmed ones marked), codec, documents, sections and groups, linked saves through `Atomic`, the queue and budgets, save poisoning, rules, pitfalls, tests.

## Full-dynamic slots

- `Docs/systems/data.md` → the Shape table's rows: every key the game saves, its writer and its doc (asked with the game's systems).
- `src/server/Data/DataConfig.luau` → `TEMPLATE` and `ORDERED` grow with the game's keys; store names start at `_V1`. Code, so filled when the first system saves, not at setup.

## Choices not taken

- RobZ's data layer as code (`DataSave`, `DataDocument`, `DataSection`, `DataCommit`, `DataLayout`, `DataSchema`, the memory backend with faults): built around islands, sections and its admin tool; it is `Docs/systems/data-compressed.md` instead. A game that builds it adds a sibling choice (`roblox-data/compressed`).
- Slash's `PacketService` (budgeted low-priority replication that replaces queued writes by path): a plain reliable event is enough until bandwidth is measured as a problem. `DataPath.dataPathStableKey`, used only by it, is left out.
- Slash's game keys in `TEMPLATE` (XP, Scrap, stats, battle pass, rewards, league) and its `Migrations/V2`, `V3`: that game's history.
- An `{{APPEND}}` into `network/net.blink`: no pack owns that file, so this pack ships it whole. When the platform pack takes it over, this event becomes an `append/network/net.blink/data.md` fragment.
- The kick history Slash kept in `Private.Table.Moderation`: it belongs to the moderation commands, not the layer.
