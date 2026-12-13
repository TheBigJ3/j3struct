# src/shared/Character

Replication config and the snapshot codec. Design: `Docs/systems/character.md`.

- `CharacterCodec` defines the wire format byte for byte. Changing an entry's layout, quantization (`WORLD_HALF_EXTENT`, `POSITION_STEP`, angle ranges), the header or the `Flag` bits changes the protocol: ship server and client together and update the format in the doc.
- Keep encoding allocation-light and branch-free per entry; it runs for every subject at `CharacterConfig.SNAPSHOT_RATE`.
- Positions outside ±`WORLD_HALF_EXTENT` can't be represented; the whole place must fit inside that cube.
- A position on the wire is a body's own root position. The local body and every remote copy of it place their root the same way, so feet land on the ground whatever the body's size. Never add a shared root-height offset.
- Timing uses `workspace:GetServerTimeNow()` on both sides; never `os.clock()`/`tick()` for anything that crosses the network.
- Codec and history stay pure (no services, no Instances beyond `Vector3`), so `tests/character/` runs them under Lune.
