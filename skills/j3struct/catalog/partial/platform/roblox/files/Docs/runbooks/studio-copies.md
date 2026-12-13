# Studio copies

Opening a local copy of the game to look at something or play-test it, without touching the live Studio session. The rules are in the root `AGENT.md` → "Seeing and testing in Studio".

## Prerequisites

- The toolchain from `./scripts/setup.sh`, and the Rojo plugin in Studio.
- {{FULL: what downloading the place needs, e.g. "an Open Cloud API key with the asset-delivery permission for the game's place, in `ROBLOX_OPEN_CLOUD_KEY`", or "nothing: the place is downloaded by hand from Studio"}}.
- The place id: `{{FULL: the published place id, or "not published"}}`.

## Steps

1. **Count the open instances:** `pgrep -x RobloxStudio | wc -l`. At the limit in the root `AGENT.md`, wait or close one of your own.
2. **Get the base copy** if `.studio/base.rbxl` is missing or stale: {{FULL: how the place is downloaded, e.g. "`curl -fsSL -H "x-api-key: $ROBLOX_OPEN_CLOUD_KEY" https://apis.roblox.com/asset-delivery-api/v1/assetId/<placeId>` returns a `location`; download that URL to `.studio/base.rbxl`", or "{{OWNER}} downloads it in Studio (File → Download a Copy) and saves it as `.studio/base.rbxl`"}}. Check that it opens before using it.
3. **Make the working copy:** copy `.studio/base.rbxl` to `.studio/<task>.rbxl`, or, for a baseplate, a new place with the settings the root `AGENT.md` lists copied over from the base copy.
4. **Open it as its own instance:** `open -n -a RobloxStudio .studio/<task>.rbxl`.
5. **Serve the project into it** on a port of its own: `rojo serve --port <free port>`, and connect the copy's Rojo plugin to that port. The live session's port is never reused.
6. **Look or play:** take the picture of the copy's window{{FULL: or through the Studio MCP's `screen_capture`, when this project uses it}}, or press Play in the copy.
7. **Clean up:** stop that `rojo serve`, close the instance, and delete `.studio/<task>.rbxl` and its captures.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| The copy shows old code | Its Rojo plugin is connected to the wrong port, or not at all | Reconnect the copy's plugin to the port from step 5 |
| The picture differs from the live game | A baseplate missing a setting that changes the look | Use the full copy, and add the missing setting to the list in the root `AGENT.md` |
