# src/server/Data

Per-player saved data: the `DataObject` class and the pieces it uses. Design: `Docs/systems/data.md`.

- Only `DataService` / `DataObject` touch `DataStoreService`. Every write is an `UpdateAsync` transform from `DataSession` (or `DataMail` for mailboxes) that checks the lock's `session`; never `SetAsync`, never a write that skips the lock check.
- Every request goes through `DataQueue.dataQueueRun`. Its body may run more than once, so transforms must be pure: no yields, no side effects beyond the upvalues they report through.
- Other systems change data only through `DataService.dataSet` / `dataUpdate` / `dataInsert` / `dataIncrement` (or by putting supported Values into a player's folders). Edit a Table section in place only inside a `dataUpdate` callback; never keep the live table to mutate later (that skips validation, observers and replication).
- Grow series with `dataInsert`; `dataUpdate` on a big table re-sends the whole subtree.
- Validate client input in the remote handler (`src/shared/Core/Validate.luau`); `dataSet` throwing is the second line of defence.
- Never write another player's key. A grant to a player who may be offline or on another server goes through `dataMailSend`; its `open` callback follows the same no-yield rule as a transform.
- A move that must survive a rollback (trade, purchase, irreversible spend) commits only after `dataSaveNow` returns true. Developer products go through `dataProcessReceipt`.
- Changing the saved shape: bump `DataConfig.VERSION` and add `Migrations/V<n>.luau` exporting a pure `dataMigrate(data, meta) -> data` (`meta` is read-only). Never edit or delete a shipped migration. A key added with a default needs no migration: `dataMigrateReconcile` fills it from `TEMPLATE`.
- `Private` keys and `DataConfig` stay server-side; everything under `Player.Data` is visible to every client.
- Studio saves to the same store names in `DataConfig.STUDIO_SCOPE`; never add a separate Studio store name.
