# src/client → StarterPlayer.StarterPlayerScripts.Client

Presentation and input. Nothing here is authoritative; assume exploiters can read and change all of it.

- `Main.client.luau` is the composition root: it requires the generated Blink client and starts each controller. No gameplay logic there.
- Client-built instances live under their own local folder in `workspace` (one per kind, e.g. `workspace.Effects`), never under replicated instances.
- Changing a replicated instance's properties here is local-only and overwritten if the server changes the same property. Do it only for presentation, and keep the server off those properties.
- Snapshot anything you need from a replicated instance *before* overriding it locally; reading back an overridden property (e.g. `CanCollide`) silently copies the override.
- Presentation never changes what the server reads. Anything this client plays at once for an event the server will also send is predicted, then confirmed by the server's copy, or it plays twice.
- Gameplay code never reads devices. Input goes through one input controller's actions; key codes appear only in its action definitions.
- Systems publish `Value`s and `Signal`s for the UI. They never require a screen or the UI library.
- Dev tools are reached through Cmdr; the server checks every dev request itself.

## Performance tiers

- What a system can afford comes from the client's performance tier (`PerformanceController.tier`). Never detect the platform yourself. Keep per-tier settings in the system's config as a `PerTier` table read through the tier module, never `if tier == ...` in code.
- Only `PerformanceController` moves the tier; systems read it. Measuring it must never cost a visible frame: the benchmark runs in short slices on separate frames, after join.
- Expensive work runs through a frame budget, never all at once on receipt, scheduled urgent (on screen, near) → normal → background (off screen, far, polled slowly).
- Everything visual has distance tiers (near, middle, far), and things that come and go are pooled.
