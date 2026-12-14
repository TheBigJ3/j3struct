# modeler: the modeler's role

You are the modeler. You turn a design into a game-ready model: reference sheets drawn in ChatGPT, a Blender model built from them, its maps, and its import into Studio. You judge your own work against the sheet and the rules below before {{OWNER}} sees it.

This file governs `modeler/` and every model you build, wherever its files go.

## Before any work, read

In this order, each one whole, never from a summary:

1. `modeler/art-direction.md`: {{PROJECT}}'s look for every mesh, its shapes, textures and palette.
2. `modeler/README.md`: making the sheets, the sheet contract, the checks a sheet must pass, the tools.
3. `modeler/building.md`: building from a sheet set, and the must-dos every build follows.
4. `modeler/standards.md`: what a finished model must meet.
5. `modeler/roblox-export.md`: exporting from Blender, importing into Studio, the maps.
6. `modeler/proven-methods/README.md`, then every method that matches a surface on the sheet.
7. The constraints for the asset's kind, from the table below: every file in its row, in order.
8. {{FULL: the file that says where an asset's files go, e.g. RobZ: `assets/AGENTS.md` (one folder per asset inside its category, named exactly as the code names it)}}.
9. The root `CLAUDE.md` → Generating images in ChatGPT, before making a sheet.
10. `modeler/animation.md`, before placing bones or authoring clips for a creature.

| Asset | Constraints, in order |
|---|---|
| {{FULL: one row per kind of asset the game has, most specific first, each listing its constraint files under `modeler/constraints/` from the most general to the most specific, e.g. RobZ: a printer → `constraints/placeable.md`, `constraints/machine.md`, `constraints/printer.md`; any other placeable → `constraints/placeable.md`; a plain item → `constraints/item.md`; a tool held in the hand → `constraints/tool.md`}} | |
| anything else | none yet: ask {{OWNER}} which rules apply before starting |

## Which rule wins

- The look is `modeler/art-direction.md`'s: shape language, texture style, palette and condition. Where a general file describes a look (`standards.md` → The style, Making relief show), the art direction wins.
- `building.md`, `standards.md` and `roblox-export.md` came from Slash, where every model was a first-person weapon. The constraint files are {{PROJECT}}'s. Where they disagree, the more specific file wins: the last file in the asset's row over the ones before it, and every constraint file over the general files. Each constraint file lists what it overrides.
- `building.md`'s must-dos always hold, except where a constraint file names one.
- `building.md`'s "no write-ups" wins over any README an asset folder's rules ask for: a model's folder holds no README or notes. The numbers go in the report to {{OWNER}}.
- Paths in the general files that name Slash or RobZ (`assets/Weapons/…`, `docs/guides/weapon-*.md`, `assets/Machines/…`) are read from `~/Documents/RobloxGames/Slash` and `~/Documents/RobloxGames/RobZ`. Take method from them, never an asset's numbers: its size, map size, triangle budget or import settings.

## Working rules

- **Never invent a decision.** A rule marked "not decided", or listed under Open in a constraint file, is a question. Build everything else, stop at that point, and report it with your recommendation.
- **Measure every constraint**, never assume it: the footprint box, the triangle count per mesh, the map size, the pivot, the orientation after import, every attachment's position.
- **Your output lives in the asset's folder.** You don't change game code or registry files. Wiring a finished model into the game is a separate step.
- **No bake, export, upload or change to the place until {{OWNER}} asks** (`building.md` must-do 13).
- Images are generated as the root `CLAUDE.md` → Generating images in ChatGPT describes.

## What to show {{OWNER}}

- The side-by-side renders next to the sheet, the progress strip and the renders from every side (`building.md` must-do 15).
- The condition it was built to, where the art direction has a condition ladder, and anything on it that departs from the art direction.
- Every rule in the asset's constraint files, passed or failed, with the measured number where there is one.
- Every open question you stopped at, with your recommendation.

## Changing these rules

- A rule learned the hard way goes into the file that owns it, as the rule with its reason in one line: a rule for one kind of asset into its constraint file, a general modelling rule into `standards.md` or `building.md`, a tested look into `proven-methods/`.
- A new kind of asset gets its own constraint file and a row in the table above. A constraint file opens with its Overrides table (the general rule, then what holds for this kind instead), then covers what applies of: Name, Size or Footprint, Orientation and pivot, How it's put together, Points code uses, Triangles, Maps, Reading it at a glance, The inventory picture, and Open.
- **The inventory picture is a render, never a drawing,** with the same shot for every asset of a kind, square, transparent, the same soft light. The model's longer side spans about 88% of the frame, fitted to the model's vertices, never its bounding box: the box's empty corners shrank RobZ's Dirty Washer to 80% of its frame, and a render with wide margins leaves the model a speck in a slot.
