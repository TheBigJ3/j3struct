---
factor: roblox-performance
choice: tiers
picked-when: The game scales its visuals and work to the device (almost every Roblox game with effects, crowds or a big world)
requires: [platform/roblox, language/luau, roblox-core/standard]
excludes: []
sources: [Slash src/client/Performance/, src/client/Controllers/PerformanceController.luau, docs/systems/performance.md; RobZ the same files, docs/systems/performance-tier.md, docs/performance.md]
---

A measured device tier and the rules every system follows to stay fast. Slash and RobZ had the tier code byte for byte the same (RobZ copied it), so it is not either game's. The platform's `src/client/AGENT.md` already says systems read `PerformanceController.tier` through `PerTier` tables and never detect the platform; this pack ships the controller those rules name. The controller's tuning moved from constants in the controller into `PerformanceConfig.luau`, because the platform's rule is that tuning lives in the system's config. RobZ's `docs/performance.md` (design for the max, budgets, events not loops, the checklist) holds for any game, so it ships as `Docs/systems/performance.md` with the game's numbers left as slots, and its first rule goes into the root's project rules.

The rules in `Docs/systems/performance.md` came from RobZ, where they were Claude's picks; the owner confirmed them for every game that picks this pack (December 2026).

## Adds

- `src/client/Performance/PerformanceTier.luau`: `Tier`, `PerTier<T>`, rank and `performanceSelect`.
- `src/client/Performance/PerformanceBenchmark.luau`: the join-time CPU benchmark in slices on separate frames.
- `src/client/Performance/PerformanceConfig.luau`: reference rate, score thresholds, start tier, backstop timings.
- `src/client/Controllers/PerformanceController.luau`: `tier` and `autoTier` Values, graphics cap, frame-rate backstop, override. Started from `Main.client.luau` as `PerformanceController.performanceStartController()`, first, before any controller that reads the tier.
- `src/client/Performance/AGENT.md`: measuring never costs a frame, only the controller moves the tier, re-measure the reference.
- `tests/performance/performanceTier.test.luau`.
- `Docs/systems/performance-tier.md`: how the tier is chosen and used.
- `Docs/systems/performance.md`: the rules every system follows, the budgets, the checklist.
- Root `40-structure` → a "**Performance first.**" bullet after the project's own rules.

## Full-dynamic slots

- `Docs/systems/performance.md` → the reference phone and the budgets table (asked with the game's platforms; "Not decided" is a fine answer at setup).
- `Docs/systems/performance-tier.md` → which systems read the tier (usually dropped at setup).

## Choices not taken

- Slash's per-system readers (effect and projectile quality tables) and RobZ's island-specific rules (one scheduler per island, server size, interest by island): game content. The generic rule (one scheduler per scope, interest by nearness) stays.
- RobZ marked its performance rules "Claude's proposal, not confirmed"; picking this pack is the owner confirming them for the new game. A game that disagrees with one edits `Docs/systems/performance.md`.
- Detecting the platform (`UserInputService.TouchEnabled`, screen size) to pick quality: both games rejected it for measuring.
- A GPU benchmark: Roblox gives no way to time GPU work; the frame-rate backstop catches a weak GPU instead.
