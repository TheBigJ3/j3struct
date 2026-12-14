---
factor: models
choice: blender-modeler
picked-when: The game needs 3D models built in Blender and brought into Roblox
requires: [platform/roblox, images/chatgpt]
excludes: []
sources: [RobZ modeler/ (AGENTS.md, README.md, building.md, standards.md, roblox-export.md, art-direction.md, constraints/, proven-methods/, prompts/, tools/), RobZ .claude/agents/modeler.md, RobZ assets/AGENTS.md, Slash modeler/ (proven-methods/frosted-ice.md, 2026-12-05), Slash's Claude memory (the model findings, 2026-10 to 2026-12), Drive To Steal modeler/standards.md → Color and building.md → 7, modeler/animation.md, assets/Pets/Chicken/, assets/Animations/Chicken/]
---

The modeler's role: ChatGPT draws a reference sheet set (a turnaround, an exploded view, an ID map, a depth map) from fixed prompts, the tools read and trace the sheet so nothing is measured by hand, and the model is built in Blender from the loaded numbers, compared against the sheet round by round, then exported geometry-only to Studio with its maps applied by hand. Slash built the pipeline for first-person knives and RobZ carried it over for machines, items and tools, keeping the general files and adding a constraint file per kind of asset. The pack keeps that split: the general files (sheet contract, building, standards, export, proven methods, prompts, tools) are engine and tool knowledge copied nearly whole, and what was RobZ's game content (art direction, the constraint files per kind) becomes a skeleton and a full-dynamic table. Worked examples stay, attributed to their game, because each rule is backed by the round it cost. Slash's later model findings, kept in its Claude memory rather than its docs, are folded into the files that own them, and Drive To Steal's greyscale rule replaced Slash's skins-only mono rule.

## Adds

- `modeler/AGENT.md`: the role, the reading list, the constraints-per-asset-kind table, which rule wins, working rules, what to show, and how a new constraint file is shaped.
- `modeler/README.md`: making the sheets, what each image is for, solving ChatGPT's refusals in the chat, the sheet contract, the ID palette, the checks, and the tool reference.
- `modeler/building.md`: the 15 must-dos and the build from sheet to finished model, step by step. From Slash's findings: form is modelled, not painted; every render runs in background Blender on the saved build; an export stops at the maps and the `.glb`, with no uploads before the import; a reskin gets one preview.
- `modeler/standards.md`: Roblox's mesh and map limits, the emissive mask, resolution, colour (every tintable map in light greyscale, metal never ending near white), triangles, geometry, shading, making relief show, and the checks before showing (no blood or gore in any image); packs add sections through `{{APPEND studs}}`, as they do to `building.md` → 4.
- `modeler/roblox-export.md`: the Roblox facts behind every rule (the FBX rig's 28× scale among them), PBR material values, glTF export, Studio import with the mesh unrotated and set up in Roblox, applying the maps, and the checks when a model looks wrong in Studio.
- `modeler/animation.md`: rigging and animating creatures: a personality decided first that shapes every clip, a rig planned from the signature poses with its reactions built into the hierarchy, reactions read from the anatomy with springs whose speed sets their weight, physical contact driving lift-off, plant and landing, a fixed base and a flexible tip, the walk's weight transfer, idle behaviour, seamless loops and GIF previews, with Drive To Steal's chicken as the worked example.
- `modeler/art-direction.md`: skeleton for the game's look, with a creature-motion section when the game has animated creatures; packs add decided looks through `{{APPEND look}}`.
- `modeler/proven-methods/`: tested looks (tinting, crystal and gem, shiny metal, frosted ice, pearl and abalone, branching tubes), with what each was tested on and when; packs add index rows through `{{APPEND methods}}`.
- `modeler/prompts/`: the sheet, exploded, ID, depth, knife and unblock prompts.
- `modeler/tools/`: `bl.py` (the Blender bridge), `sheet_read.py`, `trace.py`, `reference.py`, `compare.py`, `overlaps.py`, `render_lock.py`, copied unchanged from RobZ. They are the owner's tools and hold no comments; each module docstring is its `--help` text. `render_lock.py` keeps Slash's lock file, `/tmp/slash-render.lock`, on purpose, so renders from every project on the Mac wait for each other.
- `.claude/agents/modeler.md`: the modeler subagent, for when {{OWNER}} asks for one.
- A root `70-team` line: models are made in the modeler's role.

## Full-dynamic slots

- `modeler/AGENT.md` → the file that says where an asset's files go; the constraints table, one row per kind of asset with its constraint files (the constraint files themselves are written as each kind's first model is planned).
- `modeler/art-direction.md` → the reference image, the decided look, shapes, texture, the palette as default tints, open questions; a condition ladder only if tiers change wear.
- `modeler/prompts/sheet.md` → `STYLE`, the look as one paragraph for the image model.
- `modeler/prompts/unblock.md` → the game's Roblox page.

## Choices not taken

- RobZ's constraint files (placeable, machine, printer, item, tool) as files: their footprints, budgets, ports and names are RobZ's game; they are the example in the table slot.
- `tools/studio_import.py` and `tools/assemble_item.luau`: they upload to RobZ's group and store models in RobZ's `ReplicatedStorage.Models` layout. A project writes its own import step once its model storage is decided.
- Slash's `docs/guides/weapon-art-pipeline.md` (UVs and painting an atlas with ChatGPT, for weapons): referenced by path in the owner's Slash checkout instead of copied, as RobZ did.
- Asset folder rules (`assets/AGENT.md`): owned by the project's platform layout, so the modeler only points at them.
