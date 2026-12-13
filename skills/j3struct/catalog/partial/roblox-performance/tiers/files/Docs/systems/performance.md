# Performance

The rules every system follows so the game stays fast at its limits. The device tier systems read is `Docs/systems/performance-tier.md`; the client-side rules (per-tier settings, frame budgets, distance tiers, pooling) are in `src/client/AGENT.md` → Performance tiers.

## Rules

- **No system is a quick add.** Every new system is designed for performance and scale before it's built, by answering the checklist below.
- **Design for the max, not the average.** The worst case is a full server where every limit is reached at once. Every limit is a number in the system's config, enforced on the server. A system ships only if its worst case fits its budget.
- **Budgets first.** A budget per server and per client: frame time, memory, network bytes per second, DataStore requests. Every system gets a share and is measured against it, with the MicroProfiler, the Developer Console and `Stats`, not by feel.
- **Events, not loops.** Nothing polls; no per-object loops and no per-object `Heartbeat` connections. Timed work goes into one scheduler per scope, a queue ordered by when each thing next happens; each frame wakes only what's due, and a scope that unloads stops its scheduler.
- **Network only what a player needs.** A client gets updates only for what is near it or its own; send changes, not full state, batched per tick, through Blink; cosmetic high-frequency updates go unreliable; every remote is rate-limited and validated on the server.
- **No physics where data will do.** Game objects are anchored; things that move along known paths are data (a position, a distance along a path) that clients draw. Lightweight custom movement over Humanoids wherever possible.
- **Compact memory.** Large arrays live in buffers; no closure or table created per object per frame.
- **Luau speed-ups for hot paths.** `--!native` only where measured to gain (root `AGENT.md` → Code style → Native code); Parallel Luau (Actors) for independent heavy work.
- **Mobile is the target.** One low-end phone is the reference device ({{FULL: the reference phone, or "not picked yet"}}); if it runs well there, it runs well everywhere.

## Budgets

| Budget | Server | Client |
|---|---|---|
{{FULL: one row per budget (frame time, memory, network bytes per second, DataStore requests per minute) with this game's target for each side, or a single row "Not decided" until {{OWNER}} sets them}}

## Checklist for every new system

Answered in the system's doc before it's built:

- **What's its limit?** A config number, enforced on the server.
- **What does it cost at that limit?** Server ms, client ms, memory, network bytes per second, DataStore writes.
- **Does it tick?** Then it's an event in a scheduler, never a loop.
- **What does it render?** Distance tiers and pooling.
- **What does it send?** Changes only, to interested clients only, through Blink.
- **What does it save?** Which key, which encoding, through the data layer.
- **How is it tested at the limit?** A fixture filled to every limit, and a full server of bots or dummies.

## Testing

- A stress fixture filled to every limit, and a full server, recorded for frame time, memory and network on each build, so a slowdown shows up when it's introduced.
- Lune benchmarks for pure hot logic (schedulers, encoding); Lune timings are interpreter-only, so real per-frame costs are measured in Studio.
