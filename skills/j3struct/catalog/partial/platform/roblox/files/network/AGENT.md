# network/

Blink definitions. `net.blink` is the single source of truth for every client/server message.

- Never edit the generated `src/client/Net/Client.luau` or `src/server/Net/Server.luau`; change `net.blink`, regenerate (`./tools/bin/blink network/net`) and commit the generated files with the change.
- Output paths in `net.blink` are relative to this folder.
- Pick the smallest number type that fits (`u8`/`u16` over `f64`), and bound arrays and strings from clients (`string(..64)`, `T[..32]`) so Blink rejects oversized payloads first.
- `Call: SingleAsync` by default. `SingleSync`/`ManySync` only for measured hot paths, and never yield or error inside them.
- Renaming or reordering an event changes the wire format; ship server and client together.
- `src/server/Net/` and `src/client/Net/` must exist before Blink runs: for a missing output folder it asks y/n first, which hangs (or fails with "not a terminal") outside an interactive terminal.
