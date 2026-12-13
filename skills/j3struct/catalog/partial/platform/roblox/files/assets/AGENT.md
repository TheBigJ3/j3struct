# assets

Source files for everything drawn or heard in the game. Rojo never syncs this folder. A model is inserted into the place and the place owns it from then on. Every model is exported as geometry only, and its maps are uploaded separately and applied as a `SurfaceAppearance`.

## Where a file goes

The top level holds only the category folders below; never put a file or an asset folder straight into `assets/`. Each asset is one folder inside its category, named exactly as the code names it, so a search for a config's name finds its art too. Create a missing category folder only when nothing below fits, and add it to this table in the same change.

| Folder | Holds |
|---|---|
{{FULL: one row per category this game needs, `Category/<Asset>/` and what it holds, e.g. RobZ's `Machines/<Machine>/` (placeables), `Items/<Item>/` (things in an inventory that aren't tools), `Tools/<Tool>/`, `Characters/<Character>/` (enemies, bosses, NPCs), `World/` (maps and skyboxes), `Audio/<Use>/` (sounds, grouped by where they play), `UI/<Screen>/` with `UI/Shared/`, `Marketing/` (thumbnails, icon and ads, one dated folder per round)}}

An asset's folder holds a `README.md` (what the files are, how to rebuild them, and the measured result), the source file and its export, `Textures/`, `reference/` for sheets and prompts, `previews/` for renders, and `scripts/` for build scripts. Only the subfolders it needs.

## Paths

- Moving or renaming a folder means updating every mention of it: scripts, docs and `.gitignore` (`grep -rn "assets/<Old>"`). Scripts also build paths from parts and by climbing parent folders, so search for the bare folder name too.
- Blender files link textures by relative path (`//Textures/…`) so a folder can move. A file that links outside its own asset folder breaks when either folder moves; pack that image or keep the link inside the folder.
- Never commit Blender backups (`*.blend1`) or `__pycache__/` (`.gitignore`).
