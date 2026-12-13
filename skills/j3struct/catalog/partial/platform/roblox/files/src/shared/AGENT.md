# src/shared → ReplicatedStorage.Shared

Code both the server and clients require. It must behave identically on both sides.

- No side-specific APIs: no `Players.LocalPlayer`, cameras, input, `ServerStorage`, `ServerScriptService`, DataStores, or `RunService:IsServer()` branches. If behaviour differs per side, it belongs in `src/server` or `src/client`.
- No side effects on require: no connections, no instance creation, no `task.spawn` at module load. Expose functions; the side that uses them wires them up.
- Everything here is visible to exploiters. No secrets, no server-only tuning that leaks advantages.
- Logic both sides run stays pure where it can (no services, no Instances), so the server validates and the client predicts with the same functions, and `tests/` runs them under Lune.
