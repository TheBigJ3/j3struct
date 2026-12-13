# src/server → ServerScriptService.Server

Authority. Clients never decide outcomes; the server validates, applies, and replicates.

- `Main.server.luau` is the composition root: it requires the generated Blink server and starts each service in dependency order, passing the services it needs. No gameplay logic there.
- Replicate decisions, not results: send compact events (ids, small structs) and let clients rebuild presentation. Never replicate generated geometry or per-frame visuals from here.
- Treat every client event as hostile: validate types and ranges beyond what Blink enforces, check the player can do it now, and rate-limit. Drop invalid requests silently.
- Blink's number and vector fields let NaN and infinity through, and its strings take any bytes. Every value a handler keeps goes through one shared validation module first, never an inline check; a new kind of client value gets its check there, with a test. An unchecked value that reaches saved data can make a player's saves fail, and a rollback is a dupe.
- Never build a DataStore key, a JSON string or anything saved by joining strings that came from a player.
- Server state is plain data (tables and buffers), not Instances.
- Saved data goes only through the data service, and only the data layer touches `DataStoreService`. A schema change is a new version with a migration from the one before it; never edit or delete a shipped one.
- Dev tooling is reached only through Cmdr. The server decides who is authorized; a client-side flag only hides the console and never allows anything. A dev tool does nothing visible until its command runs, and new commands are proposed to {{OWNER}} first.
