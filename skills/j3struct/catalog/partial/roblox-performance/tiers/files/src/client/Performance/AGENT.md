# src/client/Performance

The device quality tier for `Controllers/PerformanceController`. Design: `Docs/systems/performance-tier.md`. The rules every system follows: `Docs/systems/performance.md`.

- Measurement must never cost a visible frame: the benchmark runs in short slices on separate frames, starting a few seconds after join. Anything added to it follows the same rule.
- Only `PerformanceController` moves the tier; systems read it, never write it.
- When `PerformanceConfig.REFERENCE_RATE` or the benchmark workload changes, re-measure the reference on the same machine, or every device's score shifts.
