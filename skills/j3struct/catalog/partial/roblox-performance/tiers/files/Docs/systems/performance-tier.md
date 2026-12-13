# Performance tier

One client-side quality tier, **Low / Medium / High / Ultra**, that systems read to decide what this device can afford. It comes from measuring the device, never from guessing by platform. Code rules: `src/client/Performance/AGENT.md`. The rules every system follows: `Docs/systems/performance.md`.

## Pieces

| Module | Owns |
|---|---|
| `src/client/Controllers/PerformanceController.luau` | `tier` and `autoTier` (Core `Value`s), the benchmark run, graphics cap, frame-time backstop, override |
| `src/client/Performance/PerformanceTier.luau` | `Tier` / `PerTier<T>` types and `performanceSelect` |
| `src/client/Performance/PerformanceBenchmark.luau` | the join-time CPU benchmark |
| `src/client/Performance/PerformanceConfig.luau` | the reference rate, score thresholds, start tier, backstop timings |

## How the tier is chosen

Constants are in `src/client/Performance/PerformanceConfig.luau` unless named otherwise.

1. **Start:** `START_TIER`.
2. **Benchmark** (`BENCHMARK_DELAY` after join): a workload shaped like a game's hot paths (buffers, arithmetic, small tables, calls) runs in `SLICES` slices of `SLICE_SECONDS` on separate frames (`src/client/Performance/PerformanceBenchmark.luau`). Median rate ÷ `REFERENCE_RATE` (an M-series Mac in a Studio Play client) = **score**, mapped to a tier by `SCORE_TIERS`.
3. **Graphics cap:** Roblox's graphics quality level caps the tier, low levels to low tiers (`performanceGetGraphicsCap`); Automatic doesn't cap (its level isn't readable). Re-applied when the setting changes.
4. **Backstop** (window focused): below `LOW_FPS` for `DOWN_AFTER_SECONDS` drops a tier; `UP_AFTER_SECONDS` at or above `GOOD_FPS` climbs one, never above the cap. `LOW_FPS` stays under 30, so a device on a 30 fps frame cap isn't dropped for it.
5. **Override:** `performanceSetOverride(tier)` for a settings menu; `nil` returns to automatic. `autoTier` always holds the automatic pick, so a menu can show it beside an override.

Tier = `min(benchmark tier, graphics cap)` − backstop drops, unless overridden. The local player's `PerformanceTier`, `PerformanceScore`, `PerformanceGraphicsCap` and `PerformanceDrops` attributes show the state. The benchmark measures CPU only; a weak GPU shows up in frame time and settles through the backstop.

## Using it

A system keeps its per-tier settings in its own config as a `PerTier` table and reads them when the tier changes:

```lua
Value.valueObserve(performance.tier, function(tier)
	settings = PerformanceTier.performanceSelect(MySystemConfig.QUALITY, tier)
end)
```

Distance tiers, render ranges and update rates (`Docs/systems/performance.md`) read their per-tier values this way. Systems that need the tier are passed `PerformanceController` from `Main.client.luau`.

{{FULL: one line naming the systems that read the tier and their per-tier tables, e.g. Slash's "Readers: effects (`EffectPresets.QUALITY`) and projectiles (`ProjectileController.QUALITY`)", or drop this line until there are readers}}

## Pitfalls

| Pitfall | Cause | Fix |
|---|---|---|
| Every device lands one tier off | the benchmark workload changed but `REFERENCE_RATE` didn't | re-measure the reference on the same machine |
| The tier keeps dropping on a fine device | `LOW_FPS` raised to 30 or above, so a 30 fps cap counts as struggling | keep it under 30 |
| A hitch a few seconds after join | something added to the benchmark ran in one frame | run it in slices on separate frames |

## Testing

- `tests/performance/performanceTier.test.luau`: tier order, clamping, `performanceSelect`, and the config's threshold order and frame-rate band.
- In Studio, read the local player's attributes (above) to see the pick; watch load in F9 and the MicroProfiler.

Not verified: the score thresholds are first guesses without real-phone numbers.
