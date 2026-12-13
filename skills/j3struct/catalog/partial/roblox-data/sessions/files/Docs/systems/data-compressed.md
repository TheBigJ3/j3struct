# Compressed, multi-key saves

The data layer a game builds when one JSON key per player stops being enough: a shared world saved in parts (an island, a base, a plot), items that move between keys (a chest on someone's island, a trade), or saves that must be small. It saves compact buffers instead of JSON, and saves several keys as one all-or-nothing group, so a crash or a frozen server loses recent progress but never leaves an item in two places. It came from RobZ, where islands and players save this way; that game's tables and numbers stay there. This doc is the design and its rules, so a new game can build the same.

Not built: all of it. This project saves through `Docs/systems/data.md` until a system needs this; the game that builds it rewrites this doc to describe what it built.

## When to build it

| The game has | Use |
|---|---|
| One player's progress, read and written only while they're on this server | the session layer (`Docs/systems/data.md`) |
| A world or base saved apart from its owner, edited by several players | this layer |
| Value that moves between two saved keys in one action | this layer, with every move inside an `Atomic` transaction |
| Saves near Roblox's value limit, or many small entries (blocks, cells, slots) | this layer's codec |

## Decided in RobZ, and why

| Decision | Why | Rejected |
|---|---|---|
| Loaded data in server memory is the real data; nothing reads the stored copy after the lock is taken | Atomicity lives between memory and client actions, where `Atomic` already guarantees it | Writing the DataStore on each operation: too slow, and a crash between two writes dupes |
| A crash loses, never dupes (the owner's pick, December 2026) | Losing the last seconds is acceptable; an item existing twice breaks the economy | Best-effort saves per key |
| Saves are buffers built from versioned layouts (the owner's pick, December 2026) | A buffer is a fraction of the JSON, holds any bytes (player text can't break it), and a layout refuses bad values on encode | JSON tables: big, and every string is a poisoning vector |
| Several keys save as one group through a commit record (the owner's pick, December 2026) | One extra small write per save makes a multi-key save atomic | Saving keys one by one; a single giant key |
| Only `Atomic` changes saved state | One place to get dupes right | Systems editing their tables directly |

## Pieces

| Piece | Owns |
|---|---|
| Backend (`DataStoreRoblox`, `DataStoreMemory`) | `get`, `update` (through a transform) and `remove`, each returning `(ok, value, err)`; never throws. The memory backend adds fault injection, crashes and a purity check |
| `DataQueue` | priorities, one request per key at a time, budgets, per-key write limits, retries; a pure scheduler plus the driver that runs it |
| `DataErrors` | an error's kind (`Throttled`, `Unavailable`, `Unknown`, `Rejected`, `Crashed`, `Cancelled`) and whether it retries |
| `DataValidate.dataCheckSaveable` | whether Roblox can store a value, checked by both backends before every write |
| `src/shared/Core/DataBuffer.luau` | the byte writer and reader |
| `DataLayout` | field shapes compiled into one encode and one decode |
| `DataSchema` | versions, migrations, the magic byte |
| `DataDocument` | a locked document's value and its transforms: acquire, write a slot, renew, release |
| `DataSection` | a section's two slot keys and its write transform |
| `DataCommit` | commit records: the commit and veto transforms |
| `DataSave` | the protocol: open a document, read a section, snapshot and run a group, renew, release |
| `DataService` | the live side: backend and queue, linking changes into groups, autosave, renewals, closing, lost locks |

## Codec

- **Buffer** (`DataBuffer`): `u8`, `u16`, `u32`, `i32`, `f32`, `f64`, `bool`, varints (unsigned LEB128, whole numbers up to 2^53 − 1, small ones in one byte), zigzag varints (−2^52 to 2^52 − 1) and length-prefixed strings. Reads past the end, bad bools and endless varints error.
- **Layouts** (`DataLayout`): scalars, `text(maxBytes)` (refuses malformed UTF-8 and oversize text on encode and decode), `array`, `optional`, `struct` (fields in order; names never reach the bytes), `map` (keys sorted, so the same table always gives the same bytes) and `custom` for hand-written codecs (a chunk of blocks). Each layout is one encode and one decode built from the same description, so they can't drift apart. Every number layout refuses NaN and infinity. An encode error names the field.
- **Layouts describe themselves** (`kind`, a struct's `fields`, an item, a map's key and value), so a dev tool can read a value's bytes field by field. Encode and decode never look at these, so they can't change a format.
- **Schemas** (`DataSchema`): a saved value is the magic byte, the version as a varint, then that version's payload. Every shipped version stays listed with its layout; version N carries a pure `migrate` from N − 1. Decoding uses the saved version's own layout, then migrates up one version at a time. Results: the value, `Newer` (saved by a newer server during an update: never overwrite it) or `Corrupt` (not ours, cut short, or bytes left over). Decode never throws, whatever bytes it gets.
- Buffers are saved directly in values. Roblox counts about 4/3 of their compressed size, so a payload stays under a soft limit well inside the value limit (RobZ: `BUFFER_SOFT_LIMIT`, 3 MiB against 4 MiB, checked 2026-11-17).

## Documents, sections and groups

- **A document** is one key holding a lock and two slots: `{ lock = { server, number, expires }, slots = { slot1, slot2 } }`. A slot is `{ group, seq, done, data, sections }`.
  - Opening takes the lock with the next `number`; another server can take it only once `expires` (the lease after the holder's last write) has passed. Every write checks the key still holds this server's `server` and `number`, so a server that lost the lock can't write again, even after waking from a freeze.
  - A save writes the slot this server didn't build on, so the last good save is never touched. `seq` goes up with every save; `done` says its group is known to have committed.
  - Releasing ends the lease at once and keeps `number`, so the next server takes the next one.
- **A section** is a big part of a document saved under its own two slot keys (a region of a world). A section slot is stamped with its document's lock number and the group that wrote it, and refuses a write from a lower lock number. It counts only while its document's committed slot points at it, so a section written without its document is ignored.
- **A group** is everything that must save together, snapshotted in one frame:
  1. each section's spare slot;
  2. each document's spare slot (a group of one document marks its slot `done` in that write: the write is the commit);
  3. for more than one document, the commit record, whose write is the moment the whole group becomes real.
  - A failed request leaves the group to run again from where it stopped, with the same id and the same bytes; every step is safe to repeat. A refused write (another server holds a lock, or vetoed the group) makes the group `Lost`.
  - A document is in at most one running group at a time.
  - After a commit, each document's next write marks the slot `done`; once all have, the record is removed.
- **Opening a document** settles which slot counts: the newer slot if it is `done` or its group's record says committed. With no record, the opener **vetoes** the group on the record's key. The commit refuses a vetoed group and the veto refuses a committed one, so on that one key exactly one wins, and a frozen server can never commit a group after another server loaded around it. Otherwise the older slot counts; it is always committed. Statuses: `Loaded`, `New`, `Locked`, `Corrupt` (never overwritten), `Failed`.

## Linked saves

- A document or section is the resource `Atomic` touches (`atomicTouch`, `Docs/systems/atomic.md`). Every committed transaction links the handles it touched and marks them changed; a section always links to its document. Changed, linked handles save in one group.
- Autosave runs every few seconds, saving each linked set as one group unless one of them is already in a running group, and renews the lease of any document not written lately, even while its group retries.
- `dataSaveNow(handles)` saves everything linked to them at `Critical` priority and yields until it commits (a purchase, a teleport).
- Closing saves everything linked to a document until nothing linked is unsaved, then releases it. A release written before a group's record could let another server veto it, so release only after commit.
- **Lost:** when a document can't be saved whole any more (its lock was taken, a value can't be stored, a change touched a document this server no longer holds), every document in the group and every unsaved change linked to them is dropped, the locks are released and the owner stops using them (kick, unload). The player is told the real reason, and an unsaveable loss raises an error on its own thread so it reaches the error report, with the store but not the key in the message so one cause groups as one error.

## Queue and budgets

- Priorities: `Critical` (leave saves, purchases), `Normal` (loads, autosaves), `Background` (cleanup, looking). Higher runs first; each lower priority leaves a reserve of budget for the ones above it, so background work can't starve a leave save.
- One request per key at a time, oldest first whatever its priority, so writes to a key never race or reorder.
- Budgets come from Roblox's reported budget when given, otherwise the queue's own estimate (base plus per player, per minute, per request kind: read, write, remove, list).
- Per key: writes at least `KEY_WRITE_SPACING` apart (Roblox takes about one write per key every 6 seconds) and no more than its per-minute byte throughput.
- `Throttled`, `Unavailable` and `Unknown` retry with exponential backoff and jitter; `Rejected` and `Crashed` never retry. At most a fixed number of requests run at once.
- A transform that returns nil is `Cancelled`, never a success. A transform that throws is `Rejected`. Nothing was written either way.
- Every Roblox limit lives in one config with the date it was checked; nothing else hardcodes one.

## Save poisoning

A client that gets an unsaveable value into a player's data makes their saves fail; their data rolls back, and in an economy a rollback is a dupe. Each vector is closed at more than one layer, in this order: the remote handler (`Validate`), the Atomic method (`atomicRequireWhole`, the system's own checks), the encoder (layouts, schema), then the store (`dataCheckSaveable`).

| Vector | Closed by |
|---|---|
| Instances and userdata where a value was expected | Blink's typed fields; layouts refuse wrong types; `dataCheckSaveable` refuses any non-saveable type |
| Malformed UTF-8 | payloads are buffers; player text goes through `text` layouts and `validateText`; `dataCheckSaveable` checks every string and key |
| Oversized strings | `text(maxBytes)`; `validateText`; the schema's soft limit; `dataCheckSaveable` checks the total size |
| NaN and infinity | `atomicRequireWhole`; `validateNumber` / `validateVector3`; every number layout; `dataCheckSaveable` |
| nil | a nil write is `Cancelled`, never a success; `dataCheckSaveable` refuses nil |
| JSON injection | nothing is spliced into JSON: text sits in a buffer as bytes, and keys are built from ids, never player input |

## Rules

- Only the Roblox backend touches `DataStoreService`; everything else runs on the backend interface, so the memory backend runs it under Lune and in Studio without API access.
- Game code never calls a store directly; it saves through `DataService` (open, create, touch, save now, close).
- A document's key is written only through `DataDocument`'s transforms, a section's only through `DataSection`'s, so every write checks the lock.
- A group keeps its id and bytes across retries; never start a new group for the same changes after a failed request, or a slot written by the first could be committed by neither.
- Transforms are pure: no yields, no side effects, no reads of anything that can change between runs. The memory backend's purity check runs each twice and errors if the results differ.
- Saved values are small tables of scalars and buffers; the only raw strings are the protocol's own ids. Keys are built from ids (32 hex characters), never from player input.
- Schemas: never edit or remove a shipped version. Field order is the format; a field's name never reaches the bytes.
- In Studio every key starts with a prefix (RobZ: `*`), so testing never touches players' saves.

## Pitfalls

| Pitfall | Cause | Fix |
|---|---|---|
| Two writes to one key wait seconds | Roblox's per-key write spacing | Make a new document's first save its only write; release a few seconds after the leave save |
| Hole checks pass a table with holes | `#` returns any border of a table with holes | Count the numeric keys |
| Every NaN-returning transform looks impure | NaN never equals itself | The purity check compares NaN as equal |
| A zigzag value overflows | Zigzag doubles the value | Its range is half a varint's |
| A store answer resumes the caller before it yielded | A backend that answers without yielding | Resume callers deferred |

## Testing

All on the memory backend under Lune, with the purity check on: every buffer type at its edges plus thousands of random mixed values; schema migrations across versions, `Newer`, `Corrupt` and random byte strings that must never throw, map determinism; every backend rule, fault (`Error`, `Throttle`, `Ambiguous`: written, then reported failed) and crash; the queue's priorities, per-key order, spacing, throughput, reserves, budgets, in-flight cap, backoff and give-up. The protocol test runs simulated servers sharing one world: the lock and lease, a stale server refused, sections read from the slot their document points at, two documents committing through a record, a crash after every write of a group (both documents always load from the same side), commit and veto racing both ways, a lost response on every write repeated to a commit, and a stress run of random transfers across servers that crash, freeze and take over, checking at every reload that the total never changed. `DataService`'s wiring uses `task` and services, so it is checked in Studio.
