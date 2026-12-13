# Atomic

All-or-nothing changes in server memory, in `src/shared/Core/Atomic.luau`. A change made of several parts (take from a chest, add to an inventory, record the sale) either happens completely or leaves no trace. Every change to items, money or anything else players can duplicate goes through it. Like a `Destructor`, anything can register how to undo itself, and Atomic runs those undos when a transaction fails.

## Running a transaction

```lua
local ok, reason = Atomic.atomicRun("Deposit", function(tx)
	Atomic.atomicRequire(tx, inventoryCount(inventory, item) >= amount, "NotEnough")
	inventoryRemove(tx, inventory, item, amount)
	chestAdd(tx, chest, item, amount)
end)
```

- `atomicRun(name, body)` returns `(true, body's result)` or `(false, reason)`. Reasons are whatever `atomicRequire` / `atomicAbort` gave, or `Error` (the body threw; logged with a traceback), `Yielded` or `Unbalanced`.
- **Check everything, then apply everything, with no yield between.** A yield between the check and the change is how most Roblox dupes happen. The body runs on one reused worker coroutine; a body that yields is closed and rolled back, so no other thread ever sees a half-done change.
- **Nested runs join.** An `atomicRun` inside another joins the outer transaction, so small operations (a move between two containers) compose into bigger ones (a sale) and roll back together.
- **Savepoints:** `atomicTry(tx, body)` rolls back only its own part when it aborts, and the transaction carries on, e.g. to try a fallback. A real error inside still aborts everything.
- **Async:** `atomicRunAsync(name, body)` lets the body yield, e.g. to save before a teleport. Its changes still roll back on failure, but they aren't isolated while it waits. Use it only for work that can't be done without waiting.

## Custom methods

A system defines its own operations with `atomicMethod`, so everyday code calls a named method instead of assembling Atomic changes by hand.

- `atomicMethod("<System>.<action>", body)` returns a function that takes the method's own arguments. Inside a transaction it joins it; alone it runs as its own. Either way it returns `(true, result)` or `(false, reason)`.
- Names are unique; a second method with the same name errors at load. Methods compose: a method can call other methods, and they all join one transaction.
- `atomicRequireWhole(tx, value, reason, min?)` is the guard every amount gets: a whole number from `min` (1 by default) to `Atomic.MAX_WHOLE` (2^53 − 1, the largest whole number a double holds exactly). NaN, infinity, fractions and strings all fail it, so a client can't poison state or saves through an amount.
- `atomicGetMethods()` lists every method with its calls and failures, for dev tools.
- Each system keeps its methods in `src/shared/<System>/<System>Atomic.luau`.

## Changes that undo themselves

| Function | Does now | On rollback |
|---|---|---|
| `atomicSet(tx, target, key, value)` | `target[key] = value` (any table or object) | puts the old value back |
| `atomicIncrement(tx, target, key, delta)` | adds, a missing value counting as 0 | puts the old value back |
| `atomicInsert(tx, list, value, index?)` | inserts into an array | removes it |
| `atomicRemove(tx, list, index)` | removes and returns | puts it back where it was |
| `atomicUndo(tx, revert)` | nothing | runs `revert`, like a Destructor's cleanup |
| `atomicStep(tx, apply, revert)` | runs `apply` | runs `revert` |
| `atomicDefer(tx, hook)` | nothing | nothing; the hook runs only after the whole transaction commits (network sends, effects) |

Undos run newest first, so each sees the state right after its own change.

## The ledger

Every container reports its changes, and every transaction states what it creates and destroys. At commit, each asset's moves must equal what was created minus what was destroyed; otherwise the whole transaction rolls back as `Unbalanced` and is logged. That turns a dupe or a loss bug into a refused transaction.

- `atomicMove(tx, asset, amount)`: a container's change (+5 Wood in, −5 Wood out).
- `atomicCreate(tx, asset, amount, reason)` / `atomicDestroy(tx, asset, amount, reason)`: intended creation and destruction (a drop, a craft, a sale to an NPC, splitting a bundle). A conversion destroys one asset and creates another in the same transaction.
- Amounts are whole numbers; the check is exact.

## After a commit

- `Atomic.committed` fires `(name, touched, changes)` once per top-level commit, before the deferred hooks run. The arrays belong to Atomic; copy anything you keep.
- `atomicTouch(tx, resource)` marks something changed (a player's data, a section of a shared world), so a data layer that saves several keys can link the saves one transaction touched{{IF roblox-data/sessions}} (`Docs/systems/data-compressed.md` → Linked saves){{END}}.
- `changes` lists each creation and destruction with its reason, for logs and audits.

## Request IDs

`atomicCreateRegistry(capacity)` and `atomicRunOnce(registry, requestId, name, body)` apply a client request once: a repeat returns `(false, "Duplicate")`. An ID is remembered only after its transaction commits, so a request that failed can be retried. Only the last `capacity` IDs are kept.

## Pitfalls

| Pitfall | Cause | Fix |
|---|---|---|
| An abort reads as `Error` in Lune | Lune turns an error table into a string when it crosses `coroutine.resume` | Aborts are caught with `xpcall` inside the worker coroutine and handed back as a status; keep it that way |
| "cannot resume dead coroutine" in the Roblox log | A body yielded; its worker was closed and replaced | Find the yield; move the waiting work out of the run or into `atomicRunAsync` |
| A deferred hook's error doesn't fail the run | Hooks run after commit, when nothing can roll back | Log and repair in the hook; never put a check there |
| Totals drift with no `Unbalanced` | A container changed state without `atomicMove`, or outside a run | Every amount change in a container goes through one Atomic method that reports the move |

## Testing

`tests/core/atomic.test.luau` covers commit and rollback of every change type, errors, yields, nested runs, savepoints, the ledger (moves, crafts, conversions, planted dupes and losses), hooks, touched resources, request IDs and async runs. It runs 20,000 random transactions over 20 containers with random aborts and planted dupes, checking that no aborted run leaves a partial change and totals only move by what was declared, and prints the cost of a two-container move in Lune. `tests/core/validate.test.luau` checks `atomicRequireWhole` against NaN, infinity, fractions, strings and numbers past 2^53. A game with several systems' methods adds one randomized test that runs all of them together and checks the ledger after each.
