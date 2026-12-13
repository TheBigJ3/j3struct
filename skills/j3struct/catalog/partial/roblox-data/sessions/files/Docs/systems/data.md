# Data system

Saved player data. The server session-locks every write, migrates on load, validates so nothing unsaveable reaches the store, and mirrors the data so clients can read and observe it: the public dictionary as Value instances any client reads, the public tables to their owner over Blink. Code rules: `src/server/Data/AGENT.md`, `src/shared/Data/AGENT.md`.

## Pieces

| Module | Side | Owns |
|---|---|---|
| `src/shared/Data/DataValidate.luau` | both | what can be saved |
| `src/shared/Data/DataCodec.luau` | both | Lua type ↔ Value class map; tagged JSON for `Vector3` / `Color3` / `CFrame` |
| `src/shared/Data/DataPath.luau`, `DataTree.luau`, `DataWatch.luau` | both | dotted paths, Value folders, observers |
| `src/shared/Data/DataLayout.luau` | both | the name of the public folder under each Player |
| `src/server/Data/DataConfig.luau` | server | `VERSION`, `TEMPLATE`, store names, timings, limits, kick messages |
| `src/server/Data/DataObject.luau` | server | the per-player class: sections, folders, lock session, state machine, save queue |
| `src/server/Data/DataSession.luau` | server | the lock protocol, as `UpdateAsync` transforms |
| `src/server/Data/DataQueue.luau` | server | request budget, per-key write cooldown, retries with backoff |
| `src/server/Data/DataMigrate.luau` + `Migrations/V<n>.luau` | server | upgrades and template fill |
| `src/server/Data/DataMemoryStore.luau` | server | in-memory DataStore (Studio without API access, tests) |
| `src/server/Data/DataMail.luau` | server | the mailbox, as `UpdateAsync` transforms |
| `src/server/Services/DataService.luau` | server | join and leave, autosave, shutdown, cross-server release, receipts, mail, shared keys, ordered stores, moderation, the public API |
| `src/client/Controllers/DataController.luau` | client | reading and observing `Player.Data` and the local player's `Public.Table` |

## Shape

The template is `DataConfig.TEMPLATE`, at version `DataConfig.VERSION`, in the store `DataConfig.STORE_NAME`.

| Key | Writer | Notes |
|---|---|---|
| `Private.Table.Monetization.TotalSpent` / `Receipts` | `dataProcessReceipt` | lifetime Robux spent; the last `RECEIPT_HISTORY` purchase ids, so a product is granted once |
| `Private.Table.Mail.Opened` | `dataMailCollect` | the last `MAIL_OPENED_HISTORY` opened letter ids, so a letter is opened once |
{{FULL: one row per saved key this game adds, `Section.Kind.Key`, the system that writes it, and what it holds with the doc that owns it, e.g. Slash's "`Public.Object.Experience` · `LevelService.levelAward` · lifetime XP; the level is derived, never saved (`Docs/systems/level.md`)" and "`Private.Table.Inventory.Skins` · `LoadoutService` · `[id] = { Time, Fresh }`, only items beyond the free defaults"}}

- Bans are not saved here. They use `Players:BanAsync`, which keeps reasons, duration and history, works offline and survives data wipes.

| Section | Lives in | Readable by |
|---|---|---|
| `Public.Object` | Value instances in `Player.Data` | every client |
| `Public.Table` | Lua table, sent as `DataTable` events | the owner |
| `Private.Object` | Value instances in `ServerStorage.PlayerData.<Username>` | the server |
| `Private.Table` | Lua table | the server |

- **Object sections** hold dictionaries only. Numbers are `NumberValue`, never `IntValue` (it truncates); a nested dictionary is a `Folder`. Server code may add supported Values to a folder directly; they are saved.
- **Table sections** hold bulk data and series. Edit in place through `dataUpdate`; grow with `dataInsert`, which checks and replicates only the new entry.
- Saving compiles the folders back into tables. Unsupported children and invalid entries are dropped one by one with a warning, so one bad entry never blocks a save. Client-side edits never reach the server.

## Lifecycle (`DataObject.state`)

```
Loading --Loaded--> Active --Release--> Releasing --Finish--> Released
Loading | Active | Releasing --Fail--> Failed
```

- **Join:** load; on success parent the folders, start autosave, send the `Public.Table` snapshot, fire `loaded(player, object)`. On failure kick with `DataConfig.KICK[result]`.
- **Leave:** detach the `Data` folder before anything yields; a Player torn down with it would compile empty. A final save releases the lock. If the folder was already gone, the release keeps the last good save. A player who leaves mid-load is released once the load finishes.
- **Shutdown:** `BindToClose` releases everyone in parallel, waiting up to `SHUTDOWN_WAIT`.

## Storage and locking

One key per player, `KEY_PREFIX .. UserId`:

```lua
{ version, data = { Public, Private },
  lock = { session = GUID, job = JobId, place = PlaceId, time = os.time() } | nil,
  meta = { created, saves, saved } }
```

- Every write is an `UpdateAsync` that succeeds only while `lock.session` is ours. A server whose lock was taken gets `LockLost`, fails the object and kicks the player, so nothing saves on two servers.
- **Acquire:** no lock or our own → take it. Older than `LOCK_STALE` → take it over (logged). Fresh and foreign → ask its server to release (`MessagingService` topic `RELEASE_TOPIC`; it kicks the player, which saves and releases), retrying every `LOAD_RETRY_DELAY` for `LOAD_ATTEMPTS`, then kick with `Locked`.
- Autosave every `AUTOSAVE_INTERVAL` plus up to `AUTOSAVE_JITTER` seconds; each refreshes `lock.time`.
- One save at a time per object; requests during a save merge into the next run, which compiles fresh. Nothing writes after the release.
- `DataQueue` waits for budget, keeps `WRITE_COOLDOWN` between writes to a key, and retries with doubling backoff. A release that still fails leaves the lock to go stale.
- `userIds` go with every write, so Roblox's data-removal tooling finds the key.

## Mail

Letters to a player who may be offline or on another server: gifts, admin grants, anything given across servers. A player's data is only written by the server holding its lock, so nothing else writes their key; it writes their mailbox instead.

- Store `MAIL_STORE_NAME` (the in-memory store when the player store is), key `MAIL_KEY_PREFIX .. UserId`: `{ letters = { { Id, Kind, From?, Time, Body } }, opened = { Id } }`.
- **Send** (`dataMailSend(userId, letter)`): one `UpdateAsync` that refuses an `Id` already waiting or in `opened` (`Duplicate`, counted as delivered) and a mailbox holding `MAIL_LIMIT` letters (`Full`). Then it tells the player's server: directly on this one, else through `MessagingService` topic `MAIL_TOPIC`. A lost message only delays the letter to their next collect.
- **Collect** (`dataMailCollect(player, kind, open)`): reads with the cache off, calls `open` for each letter of that kind not in `Mail.Opened`, records the ids it gave, saves the player's data, then removes those letters and adds them to the mailbox's `opened`. A crash before the save leaves the letters to open again; a crash after it leaves them listed but skipped. One collect per player and kind runs at a time.
- `open` must not yield and only changes the player's data, so the item and its opened id are saved together.
- `mailed(player)` fires when a letter arrives for a loaded player on this server; the system that owns the kind collects.

## Shared keys

Data no single player owns (a league's rows, a global counter): store `SHARED_STORE_NAME` (the in-memory store when the player store is).

- `dataSharedUpdate(key, transform)` rewrites a key with what `transform(stored)` returns and gives that value back; `dataSharedGet(key)` reads one. Both go through `DataQueue` and return false when the store can't be reached.
- `transform` follows the transform rule: no yields, safe to run more than once. Keep it in the owning system's folder as a pure function.
- Nothing here is locked to a server, so a transform must give the right result whatever order servers write in (keep the higher of two counts, never add twice).

## Ordered stores

Saved numbers listed in `DataConfig.ORDERED` (empty until a game adds one) are mirrored into an OrderedDataStore each (key: the UserId as a string, value: a whole number), for Roblox's leaderboards and the game's global boards.

- Written after a successful autosave and the final save on leave, from the values that save held, only when the number changed. A save that keeps the last good one (the Data folder was gone) writes nothing.
- No ordered stores while the player store is the in-memory one.
- `dataOrderedTop(path, count)` reads the highest entries of one store (at most 100, an ordered store page's limit), always from the live scope, even in Studio.
- The stores open in a thread after `dataStartService`; `opened` fires once they are (`dataIsOpen()` says whether it already did). Reading an ordered store before that fails.
- Store-wide jobs (a backfill) use `dataScanStored(cursor, count)` for a page of saved players and `dataOrderedRaise(path, userId, value)`, which never lowers an entry. Both wait for `BACKGROUND_HEADROOM` of request budget first, so live saves go first.

## Versions and migrations

- Migrations run from the stored version to `VERSION`. Each gets the data and the save's `meta` (read-only: how often and when it was saved). Then `dataMigrateReconcile` fills missing keys from `TEMPLATE` (never replaces a present value, even of the wrong type), then everything is validated. `DataService` refuses to start if a migration step is missing.
- **Newer data is never loaded** (`Outdated`): the player is told to rejoin; nothing is written.
- **Data that fails to migrate or validate is never overwritten** (`Corrupt`): the lock is released untouched and the player kicked; restore with `dataRollback`.

## Rollback exploits

Attack: a remote accepts an unsaveable value (Instance, bad UTF-8, huge string, NaN), every later save fails, the exploiter trades the item away, leaves, and the old save returns. Defences:

1. **Checked at the remote.** Every value a handler keeps goes through `src/shared/Core/Validate.luau` first.
2. **Checked on the way in.** `dataSet` / `dataInsert` / `dataIncrement` validate and throw at the caller. `dataUpdate` on a Table path checks the result, removes what can't be saved, then throws.
3. **Saveable:** booleans, finite numbers, valid UTF-8 strings up to `LIMITS.maxString`, finite `Vector3` / `Color3` / `CFrame`, dense arrays or dictionaries. Keys: valid UTF-8, no `.`, no leading `$`, no control characters, up to `LIMITS.maxKey`. No metatables or cycles; depth up to `LIMITS.maxDepth`.
4. **Checked before every write.** The snapshot is validated and its JSON measured (warn at `SIZE_WARN`, refuse at `SIZE_LIMIT`). A refused save keeps the last good one; `MAX_FAILED_SAVES` in a row kicks the player.
5. **Save before you commit.** `dataSaveNow` yields until saved. `dataProcessReceipt` records the `PurchaseId` and saves before returning `PurchaseGranted`, so a product is granted once even across a rollback.

## API

- Server (`DataService`): `dataGet`, `dataSet`, `dataIncrement`, `dataUpdate`, `dataInsert`, `dataObserve`, `dataSaveNow`, `dataProcessReceipt`, `dataMailSend`, `dataMailCollect`, `dataSharedGet`, `dataSharedUpdate`, `dataScanStored`, `dataOrderedRaise`, `dataOrderedTop`, `dataIsOpen`; signals `opened`, `loaded`, `released`, `mailed`. Moderation: `dataReadStored`, `dataListVersions`, `dataRollback`, `dataWipe`.
- Client (`DataController`): `dataGet(path, player?)`, `dataObserve(path, fn, player?)`, `dataIsLoaded()`, `loaded`. `Public.Object` works for any player, `Public.Table` only for the local one.
- Paths are `Public|Private` `.` `Object|Table` `.` keys.
- Server Object observers fire a step late (deferred `Changed`); Table observers fire immediately.

## Network

`Public.Table` goes to its owner as the reliable Blink event `DataTable` (`network/net.blink`), in order:

| Event | Meaning |
|---|---|
| `{ Path = "", Value = table }` | the whole table, on load |
| `{ Path = "A.b", Value = v }` | set (`nil` removes; at an array index, removes and shifts) |
| `{ Path = "List", Value = v, Insert = true, Index = i? }` | append, or insert at `Index` |

## Studio

With *Enable Studio Access to API Services* on, Studio opens every store (player, mail, shared, ordered) under the same name as live but in the scope `STUDIO_SCOPE`; live servers use the default `global` scope, so a playtest never reads or writes live data. Never add a separate `_Studio` store name. Off (or `STUDIO_MEMORY_STORE = true`), an in-memory store is used and nothing persists. `dataListVersions` / `dataRollback` need the real store.

## Pitfalls

| Pitfall | Cause | Fix |
|---|---|---|
| A player's data saves empty on leave | The `Data` folder was destroyed with the Player before the save compiled | Release detaches the folder before anything yields, and keeps the last good save when it's already gone; never yield before `dataRemove` |
| A transform runs twice | `UpdateAsync` may retry its callback | Transforms are pure and report through upvalues reset at their start |
| An `IntValue` loses decimals | It truncates | Object sections use `NumberValue` only |
| A big table re-sends every change | `dataUpdate` replicates the whole subtree | Grow series with `dataInsert` |
| A gift is granted twice across a rollback | Granted before the save landed | Grant through `dataProcessReceipt` or mail, which save before confirming |

## Testing

`tests/data/`: `dataValidate` (every unsaveable kind, by name), `dataCodec` (tagged values, paths, observers), `dataMigrate` (order, gaps, newer data, reconcile, every `Migrations/V<n>` up to `VERSION`), `dataSession` and `dataMail` against `DataMemoryStore`. `DataService` and `DataObject` use services and `task`, so they are checked in Studio.

A game whose saves outgrow one key per player (a shared world, items that move between players' keys, data that must be compact) builds the layer in `Docs/systems/data-compressed.md` instead.
