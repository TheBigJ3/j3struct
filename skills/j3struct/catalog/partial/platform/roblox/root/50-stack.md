**This is the stack. New work uses it and does not add alternatives (no other sync tool, networking library, package manager, type checker, test runner or console) without {{OWNER}} agreeing.**

- **Engine:** Roblox, in Luau.
- **Sync:** Rojo (`default.project.json`). Rojo manages only the folders it maps; the place keeps the rest.
- **Toolchain:** Aftman pins Rojo, luau-lsp and Wally (`aftman.toml`). Blink is pinned and checksum-verified by `scripts/setup.sh` instead, because Aftman can't unpack its `.tar.xz` releases.
- **Packages:** Wally (`wally.toml`; `wally.lock` is committed, `Packages/` is gitignored).
- **Networking:** Blink, generated from `network/net.blink`. No hand-written RemoteEvents.
- **Types:** luau-lsp, run by `scripts/check.sh` against Roblox's definitions.
- **Tests:** Lune, pinned in `aftman.toml` and run by `scripts/test.sh`.
- **Dev console:** Cmdr, through Wally. Its built-in commands are not registered.
{{FULL: anything else this project's stack has, e.g. Open Cloud for uploading images, meshes and sounds, or Blender for models; drop this line if none}}
