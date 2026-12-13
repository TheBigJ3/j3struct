# Character system

Custom character replication. Roblox never replicates characters (`Players.CharacterAutoLoads` is off and the server makes no characters): each player's body exists as a physics body only on their own client, the server keeps positions from compact updates, and everyone else sees a remote body placed from unreliable snapshots. The client is authoritative for its own movement within the server's checks; the server is authoritative for spawns and history. It replaces Roblox's replication because that sends every character's physics to everyone, which stops scaling with players, and gives the server no history to check hits against. Code rules: `src/shared/Character/AGENT.md`.

## Entry points

| Module | Side | Owns |
|---|---|---|
| `src/shared/Character/CharacterConfig.luau` | both | rates, limits, validation tuning, `Flag` bits |
| `src/shared/Character/CharacterCodec.luau` | both | snapshot packing (`characterEncodeSnapshots`, `characterDecodeSnapshot`) and sequence comparison |
| `src/server/Character/CharacterHistory.luau` | server | per-subject sample ring buffer; `characterSampleAt` for lag-compensated checks |
| `src/server/Services/CharacterService.luau` | server | spawns, input validation, history, snapshots, streaming focus |
| `src/client/Controllers/CharacterController.luau` | client | the local body: build, send state, corrections, flags |
| {{FULL: the module that draws remote bodies, e.g. RobZ's `src/client/Controllers/AvatarController.luau` with `src/client/Avatar/*`}} | client | remote bodies from snapshots |

Not built: `CharacterService`, `CharacterController` and the remote-body controller; the codec, history and config ship ready, and the rules below are how the rest is written.

## Flow

```
client --CharacterState (unreliable, SEND_RATE)--> CharacterService: validate → history
CharacterService --CharacterSnapshot (unreliable, SNAPSHOT_RATE)--> every client
remote-body controller → per-body buffer → root placed at server time − adaptive delay
```

Rates: `CharacterConfig.SEND_RATE` and `SNAPSHOT_RATE`. Reliable side channels: `CharacterRoster` (slot ↔ player for everyone), `CharacterSpawn` / `CharacterDespawn` (owner only), `CharacterCorrection`, `CharacterSyncRequest`, `CharacterResetRequest`, `CharacterTeleport`. Payloads: `network/net.blink`; the snapshot is a `buffer` field.

## Bodies

- **The local body** is cloned by `CharacterController` on `CharacterSpawn`, unanchored with its Humanoid simulating, and set as `LocalPlayer.Character` on this client only, so Roblox's default controls and camera work on it.
- **Every other body is a remote copy:** the root anchored and moved by code, limbs on their Motor6Ds for the Animator, the Humanoid's state machine off, nothing colliding, queried or touched, in its own collision group that never collides with `Default`. A Humanoid forces torso `CanCollide` back on, which is why the collision group is what keeps players from standing on remote bodies.
- {{FULL: which rig bodies use, e.g. RobZ's "every player's Roblox avatar on one shared R15 body, published as `ReplicatedStorage.AvatarRigs/<UserId>`; the local body is the same rig", or Slash's "movement is a blank R6 rig; others are drawn as R15 avatars"}}

## Spawning

- A client sends `CharacterSyncRequest` once its controllers listen. The server answers with the roster, then spawns the player: a slot, a spawn, `CharacterSpawn`, the roster entry for everyone.
- **Spawn choice:** the spawn provider (`characterSetSpawnProvider`, set by the system that owns where players start), else a random enabled `SpawnLocation`, else `CharacterConfig.FALLBACK_SPAWN`.
- **Respawn:** the reset button and the local Humanoid dying send `CharacterResetRequest`; falling under `FallenPartsDestroyHeight` + `FALL_MARGIN` respawns too. Both are limited to one per `RESET_COOLDOWN`, since the client keeps sending until its new body arrives.
- **Teleporting** (`characterTeleport`): the server records the new position as the latest sample, newer than any before it, resets jump height and last ground to it, moves the streaming focus, and sends `CharacterTeleport`. Updates sent from the old spot fail the speed check and are corrected to the new one.
- **Streaming focus:** each player has an invisible anchored focus part as `Player.ReplicationFocus`, placed at a spawn before the body exists and following it once it has travelled `FOCUS_STEP`, so the world streams in before the body arrives.

## Wire format

- `CharacterState` carries time (`GetServerTimeNow`), root position, facing yaw, the camera's pitch, flags.
- Snapshot (`CharacterCodec`): packets of at most 900 bytes, split when needed; a 10-byte header (u16 sequence, f64 server time) and 16 bytes per subject: u8 slot, position at `POSITION_STEP` over ±`WORLD_HALF_EXTENT` in 24 bits per axis, u16 yaw, u8 pitch, u8 flags, u16 age in milliseconds.
- **Each entry carries its own age.** Sends and snapshots run on separate clocks; stamping samples with the packet time makes them repeat and jump. A repeated sample has the same time as the last and is dropped.
- **Flags** (`CharacterConfig.Flag`): `Airborne`, `Climbing`, `Swimming`, read from the local Humanoid; other systems add theirs through `characterSetFlag`, up to 8 bits.

## Server validation

- Per update: the player holds a slot; a token bucket allows twice the send rate; the time is within `TIME_TOLERANCE` of server time and newer than the last; horizontal speed and rise stay under `MAX_HORIZONTAL_SPEED` and `MAX_RISE_SPEED` with slack (`SPEED_SLACK`, `DISTANCE_SLACK`). The time since the last accepted update counts for at most `MAX_MOVE_GAP`, so a client that stops sending and then reports a far position is corrected instead of teleported. A failure sends `CharacterCorrection` with the last accepted position.
- **Every send-back is recorded as a sample stamped with the server's time.** Updates the client sent before the correction reached it are older and dropped silently; without this each one in flight fails the same check and sends the body back again, a rubber-band loop.
- **Air:** off the ground a body's height may not pass a jump at `JUMP_SPEED` from where and when it last stood, then a fall under `workspace.Gravity` (`AIR_HEIGHT_SLACK`, `AIR_TIME_SLACK`). Falling is never limited, so falling off the world still reaches the fall respawn.
- The client's flags never excuse a move: climbing and swimming are checked like walking.
- {{FULL: the world checks this game adds, e.g. RobZ's wall sweep (a thin probe trailing the root against the move, against blocks and a `Blockcast`, with up-then-across and across-then-down routes before refusing) and hover check (an open top under a footprint wider than the body); or "none: speed and air checks only"}}
- `characterSampleAt(subject, time)` interpolates history for lag-compensated checks; `HISTORY_SECONDS` must cover the deepest rewind. A time before the oldest sample returns nil.

## Remote bodies

- **Adaptive delay:** render time = server time − delay; target = snapshot interval + mean lateness + a margin of the lateness deviation, clamped and slewed (`INTERP_DELAY_*`).
- Interpolation between samples; brief extrapolation (`EXTRAPOLATION_LIMIT`), then hold; a jump past `TELEPORT_DISTANCE` resets the buffer. Late samples that rewrite an already-drawn moment are settled onto, never snapped to.
- **Update rate:** every body in view is placed every frame; out of view, every few frames, staggered, under a frame budget (`src/client/AGENT.md` → Performance tiers). All roots placed in a frame go into one `workspace:BulkMoveTo`.

## Pitfalls

| Pitfall | Cause | Fix |
|---|---|---|
| Remote bodies stutter and repeat steps | samples stamped with the packet time instead of their own age | keep the per-entry age |
| A refused move snaps back several times | updates in flight before the correction each fail the same check | record the send-back as a server-stamped sample |
| Bodies float or sink by their size | a shared root-height offset applied on one side | place the root at the wire position on both sides |
| Players stand on remote bodies | the Humanoid turned torso collision back on | the remote-body collision group never collides with `Default` |
| Positions clamp at the map's edge | the place is bigger than ±`WORLD_HALF_EXTENT` | raise the extent and lower the precision together, keeping 24 bits per axis; ship server and client together |

## Testing

- `./scripts/test.sh`: `tests/character/characterCodec.test.luau` (round-trip error per field, packet split and size, sequence wrap) and `characterHistory.test.luau` (interpolation, refused rewinds, flag windows).
- In Studio, a dev tool that spawns test bodies replicating exactly like players (`$dummies` in both source games) checks remote bodies alone. Publish counts, delay and bytes per second as attributes to watch them live.

Not built: interest management (every client gets every subject); delta position encoding.
