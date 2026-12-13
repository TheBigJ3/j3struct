# tests

Lune unit tests for code whose result depends only on its inputs. `./scripts/test.sh` runs every `*.test.luau`; anything else here (fixtures, helpers) is loaded by tests. `tests/` is outside `src/`, so Rojo never syncs it.

- One folder per system, named in lowercase after it (`tests/<system>/`).
- Load game modules with `Test.load("src/...")` from `tests/loader.luau`. It provides `@lune/roblox` datatypes and enums, maps `ReplicatedStorage.Shared` to `src/shared`, gives `Players` as a server with nobody in it, and maps `script.Parent` to the module's folder (with `Name`, `GetChildren()`, `IsA("ModuleScript")`, so catalogs load). Code needing services, instance events or the engine can't run here; keep it out of the pure modules. A test may build plain `@lune/roblox` instances for code that only reads and writes them; their signals never fire.
- Report through `Test.check(ok, label)` and end with `Test.finish()`. Print the measured numbers a reviewer needs (errors, gaps, timings), not just pass/fail.
- Random scenarios use `Test.random(seed)`, never `math.random`, so a failure reproduces. It is Park–Miller: every product stays under 2^53, so it's exact in a double. A bigger multiplier loses bits and repeats within about 15k draws.
- **Never hardcode tuning or content.** Balance values (speeds, damage, prices, timers, odds, limits) and content lists (which items or levels exist, their names and tiers) change often; a test that asserts them breaks on every balance pass. Read the value from its config and assert the behaviour or relation (a level's XP is above the previous one). When a test needs specific content, build a fixture instead of relying on the live catalog: `Test.scope(provided)` loads modules with stand-ins for the repo paths in `provided`. Hardcode only fixed contracts (codec formats, axes, math identities).
- A fixture that snapshots live data (a rig measured in Studio) is regenerated when its source changes.
- Tests never touch Studio, the network or files outside the repository. Lune timings are interpreter-only; measure real per-frame costs in Studio.
