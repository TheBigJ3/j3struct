# Building a model from a sheet

How the modeler (Claude) turns a finished sheet set into a Blender model, using the tools in `modeler/tools/`. Making the sheets is in `modeler/README.md`; what the finished model must meet is in `modeler/standards.md`; export, import and the maps are in `modeler/roblox-export.md`, and UVs for an AI-painted atlas in Slash's `docs/guides/weapon-art-pipeline.md`.

## Must-dos

No write-ups: a build makes the model, its maps and its preview images, nothing else. No README for the asset, no notes files, no comments explaining values in the build script; {{OWNER}} judges the renders, and the script and `compare.json` already hold every number.

Every build follows these. Each one is a mistake that has already cost a round.

1. **The blockout is round one, never the result.** Tracing and extruding gives a shape whose outline matches; every part then gets modelled until it looks like the sheet from every angle the sheet shows. A grip left as a plain cylinder, gems left as flat discs, facets left as thin grooves: the first Ruby Bayonet build stopped there with an outline score of 0.956, and the owner called it a failure a real modeler would be fired for. Form the sheet shows (a thick rounded edge, piping that stands proud, a candy dome, a round-section ring) is built as geometry and relief, one part at a time, each perfected against the sheet's close-up before the next. A painted atlas on an unchanged mesh is only for a pure pattern skin: Slash's Gingerbread Karambit, its icing painted flat on the default slab, "looks like a cardboard knife". A model built under older rules is judged against this before it is imported, never against its own preview.
2. **Tools measure, you judge.** The tools find views, trace edges, load numbers and diff pixels. What a part is, where it sits, how thick it is and how to build it is decided by looking at the images. Never write a script that guesses those; one that did (`place.py`, exploded → assembled placement) was thrown out because reading the images did it better.
3. **Look at every image before building**, at full size, never from a contact sheet: the sheet's views, the exploded view, the close-up, the 3/4 view, the depth map, and each tool's check picture.
4. **Run the exploded-vs-assembled check** (`modeler/README.md` → Checks) before the first mesh: the same parts, counts, shapes and arrangement in both. Build the assembled view's version when they disagree (the Ruby's exploded pommel cap is a short band; the assembled one is a tall rounded cap).
5. **Build exactly the exploded view's parts**, each to its own shape, hidden shapes included. No invented parts, no two parts merged into one. The exploded view says what the pieces are and what each looks like on its own, never how a piece is made: one piece may be built from several components (step 6, How a part is made).
6. **Build on loaded numbers, never typed ones.** Outlines, holes and creases come from `reference.load(...)` inside the build script. Copied coordinates drift; an eyeballed shape never matches (the Gingerbread blade took three guesses before it was traced). Use the whole profile, never a summary of it: the second Ruby build took the grip's median width and gave every band one radius, which flattened the sheet's swell to a straight cylinder.
7. **One scale for the whole model**, from a known size: the size the asset's constraint file sets (a footprint, a size against a player), the base mesh for a skin, or a weapon class's length (Slash's `docs/guides/weapon-models.md` → Melee weapons). Never from the sheet alone.
8. **Depth is relief, not distance.** Use it for which way faces slope, where creases fall, what stands out and what is set in. Thickness comes from a view that shows the part edge-on, the 3/4 view, the close-up, or the base mesh.
9. **Grey depth is geometry; red to yellow is texture.** Engravings go into the maps (normal, colour, roughness), not the mesh. Something set into an engraving that has its own form, like a stone, is a part of its own.
10. **One rebuild script per asset** that builds the whole model from nothing, so a rerun gives the same model. Never save {{OWNER}}'s open `.blend`. Every render (`compare.py`, look and orbit renders) runs in a background Blender on the saved build, `build/<Asset>.blend`, which the script writes when run with `-- --save <file>`. The open Blender only receives the built geometry when {{OWNER}} wants to look at it: a `compare.py --live` render once hit a stray vertex 160 studs out and crashed it with other scenes unsaved (Slash's Trophy Bayonet). Refuse a vertex more than a few studs out before any render; after a crash, point {{OWNER}} at `$TMPDIR/<pid>_autosave.blend` (File → Recover → Auto Save).
11. **Compare every round, change one thing per round, keep the progress strip.** A round that makes a view worse is reverted. The silhouette score is necessary, not sufficient: refinement is judged on the side-by-side and shading-check renders (step 6).
12. **Start from what's already been tested, then look up how it's done before inventing a way.** Read `modeler/proven-methods/` first: a look tested there in Studio (faceted crystal and gem surfaces, shiny metal, tinting) is where any similar surface starts, including ones by another name (abalone, pearl, ice). The Reef Karambit's first blade ignored the tested crystal recipe and rebuilt the facets as geometry. When a part's look is new to you (crystal, glass, glow, fabric, fur, worn metal) or a round's fix isn't working, research how game artists make it, through {{OWNER}}'s Chrome (Claude in Chrome), before building. Good sources: the Roblox Creator docs and DevForum for what Roblox renders (check the post's date; older engine limits change), the Polycount wiki and forum, the Blender manual and Blender Stack Exchange, tutorial pages with screenshots. Read only: no logins, no downloads (no .blend files, add-ons or scripts), no posting. Prefer the trick a game uses to fake it (a normal map, metalness, a painted highlight) over modelling it for real, and try it on the model before believing it. Keep it to the question at hand. What works and applies beyond this model goes into `modeler/proven-methods/`, with what it was tested on and when.
13. **No bake or export until {{OWNER}} asks.** During rounds the model is judged on its live materials (`compare.py`'s look renders and your own Blender renders), which take seconds. Baking the maps (steps 7.3–7.4) and exporting (step 8) wait until {{OWNER}} has approved the model and asks for the export: a full bake takes tens of minutes, and every change after it would need another one. An export is the maps made by their method and the geometry-only `.glb`, then stop: no Blender renders of the export maps on the model, since the look exists only in Roblox's `SurfaceAppearance`, and no uploads until {{OWNER}} has imported the mesh (Slash's Trophy: a fix after an early upload changed the UVs and wasted it). Check the `.glb` by its data: node names, no images, winding, folded faces.
14. **One render at a time, and plain grey for mesh checks.** Several builds can share this Mac and its GPU, and two renders at once ran it out of memory (the Reef and Frost Karambits). Run every Blender render and bake through `modeler/tools/render_lock.py -- <command>` (`compare.py` takes the lock itself), so a second one waits. When only the mesh changed and the materials are already right, check it in Workbench, solid plain grey with no materials: seconds instead of an EEVEE or Cycles render. Render the materials again only when they changed, or for the side-by-sides shown to the owner.
15. **Meet `modeler/standards.md` before showing anything.** Show {{OWNER}} the side-by-side renders next to the sheet, the progress strip, and renders from every side.

## Prerequisites

- A sheet set in the asset's folder that passed `modeler/README.md` → Checks: `stylesheet.png`, `stylesheet-depth.png`, and `stylesheet-exploded.png` / `stylesheet-id.png` for `sheet.md` sheets.
- Blender open with the bridge on port 9876 (`modeler/tools/bl.py`; it returns what the code prints, and a `result` variable that `-c` code sets) for loading references and showing built geometry; every render runs in background Blender (must-do 10).
- `/opt/homebrew/anaconda3/bin/python3` for the tools (numpy, PIL, scipy); the system `python3` has no numpy.
- **Where things go** (`modeler/AGENT.md` → Before any work). The asset's folder, named exactly as the code names the asset, holds the sheets, `axes.json`, the maps, the `.glb`, `previews/`, the rebuild script in `scripts/`, and the tool outputs in `build/` (`build/sheet_read`, `build/trace`, `build/compare`).
- **Units.** The asset's constraint file sets them (RobZ's placeables, items and tools: 1 Blender unit is 1 stud). A skin is built in its base mesh's frame and units so it drops onto the same rig. Without either, model at real size in metres (`modeler/roblox-export.md`).
- **Axes.** Write which model axes each view shows into `axes.json` (`{"side": ["-y", "+z"], "backside": ["+y", "+z"]}`) and pass `--axes` to every tool, so every run agrees.

## 1. Read the sheet

```
python3 modeler/tools/sheet_read.py <asset>/stylesheet.png --layout knife|upright --depth <asset>/stylesheet-depth.png --out <asset>/build/sheet_read
```

Open `sheet_read.png`. Every view has its box, in the right order, and each separate part is its own component.
- Two parts that touch on the sheet (a ball on a hand) come out split. That is right.
- One part split in two is a colour neck read as a gap. It may happen on one side of a symmetric part and not the other. Name both pieces as one part in step 2 and build it once, mirrored.
- The depth's per-view shift and outline IoU are in `sheet.json`. If the IoU is still low after the shift, or the registered depth (row 3 of `sheet_read.png`) doesn't sit on the views, the depth map drew a different shape: regenerate it through Edit.

## 2. Trace

```
python3 modeler/tools/trace.py <asset>/build/sheet_read --known side:height=<studs> --names exploded:1=blade,2=guard,... --out <asset>/build/trace
```

Open `trace.png`. Corners stay sharp, holes are their own polygons, and ridges and valleys follow the depth map's creases. Corners rounded off: lower `--tolerance`.

- **On a knife sheet the side view traces as one part,** the whole assembled knife. Each part's own outline comes from the exploded view.
- **The exploded view draws each part at its own size** (the Ruby's blade at about 0.80 of the side view, its rings at 0.72). A part's size and place always come from the assembled view. Scale each exploded outline to the width or height the part has in the side view, with a per-part `--known <view>:<part>:<height|width>=<studs>` or in the build script; only its shape comes from the exploded view.

## 3. Load the reference

See it in Blender:

```
python3 modeler/tools/reference.py <asset>/build/trace --sheet-read <asset>/build/sheet_read --axes <asset>/axes.json --live
```

Each view lies on its own plane with the sheet behind it: outlines yellow, holes cyan, ridges green, valleys magenta. Use it to look, then build in the script from the same numbers:

```python
import sys; sys.path.insert(0, "modeler/tools")
import reference
ref = reference.load(trace_dir, axes, sheet_read=sheet_read_dir)
side = ref["side"]
blade = side["parts"]["blade"]
outline = blade["outline"]
holes, creases = blade["holes"], blade["creases"]
relief = reference.depth_along(side, p0, p1, 64)
engraving = reference.engraving_core(side, "blade")
profile = reference.width_profile(side, "knife")
```

| Call | Gives |
|---|---|
| `blade["outline"]` | (N, 3) points in model space, in studs |
| `blade["holes"]`, `blade["creases"]` | holes, and creases with their kind (ridge or valley) and points |
| `reference.depth_along(side, p0, p1, 64)` | relief along a line: 1 nearest, NaN off the shape |
| `reference.engraving_core(side, "blade")` | the engraving's mask, with each pixel's studs |
| `reference.width_profile(side, "knife")` | the half-width at every pixel row: `at_studs`, `half_studs`, `low_studs`, `high_studs` |

`reference.py --clear` removes it. It leaves the viewport's wire colour on Object.

## 4. Block out

Get every part into place with the right outline, built from the loaded outlines and profiles (`reference.width_profile` gives a part's width at every sheet pixel row). This is round one only; how each part is built is decided in step 6.

- A part hidden in the assembled model takes its exploded outline, scaled to the assembled view, and sits where the assembled view puts the part it hides under.
- Put each part where the assembled view shows it. The exploded view gives its shape, never its place or size.
- **Thickness of a part the sheet never shows edge-on:** read it from the 3/4 view and the close-up as a proportion of a width you know (a ring's band against the grip's width, a gem's dome against its diameter), and match it to the same part on the base mesh where one exists.
{{APPEND studs}}

## 5. Compare the blockout

```
python3 modeler/tools/compare.py <asset>/build/sheet_read <asset>/build/<Asset>.blend --objects <part>,<part> --axes <asset>/axes.json --trace <asset>/build/trace --out <asset>/build/compare
```

Red is what the sheet has and the model misses, blue what the model adds.

- The mismatch splits into what size and position explain and what is shape. A size share that won't go away after you fix the scale in the build script means the model's outline and the sheet's edge disagree: check it in the overlay before scaling again.
- Don't trust `--apply`'s move on a rigged weapon, because it moves the geometry against its pivots.
- The back-side view of a knife sheet repeats the blade unmirrored and never fully matches; judge the first side view.
- **Every red or blue stretch is work.** The red and blue along a grip or a cap are often one or two pixels wide and easy to pass over, so compare.png also draws the edge per row twelve times larger, and the console lists the longest runs: the side, whether the sheet or the model is wider, where along the part, by how many pixels. Fix each run, unless the sheet explains it. A run of rows that alternates red and blue down a grip is the profile's shape missing (a swell, bands stepping out), not noise.
- Move on when no run is left that the sheet doesn't explain. A high score here means the outline is done, nothing more.

## 6. Refine, part by part

This is where the model is made; it takes most of the rounds. For each part, worst first:

1. **Put the part's render beside the sheet.** `compare.py` writes `look.png` every run: per view, the sheet crop, the model with its materials, plain grey from the view and at 3/4, and the edge match. Add a 3/4 render next to the sheet's 3/4 view and close-up. List every difference you see (shape, profile, facets, bands, bevels, proportions) and work through it; the list is for this round, not a file.
2. **Model the differences** into the build script (How a part is made, below).
3. **Check the shading in plain grey** (`compare.py`'s shading check, or a grey solid viewport render) from the view and from a 3/4 angle. Pinched, crumpled or streaked faces are fixed before going on (`modeler/standards.md` → Shading).
4. **Re-run `compare.py`.** The outline must stay where step 5 left it. The edge match (sheet creases against the model's edges) shows facets still missing and edges the model invented: both shares should rise round by round (the first Ruby blockout: 64% and 58%).
5. **Repeat until nothing is left on the list for that part,** then take the next part.

### How a part is made

There is no set way to build any kind of part. Every model is read from its own sheet, and two parts that look alike may need different construction.

- **One shape on the sheet may be several components.** The Ruby's grip read as one cylinder, but it was a run of separate bands, each its own short rounded cylinder, with rings between them and each band a little wider toward the middle. Look for where a surface changes: a crease, a step, a highlight or shadow line across it, a turn in the width profile. Each is a likely joint between components.
- **Build with whatever pieces make it easiest.** Add simple shapes and join them, or cut one away from another (a seat cut into a cap, a groove taken out of a block). One mesh at the end doesn't mean one shape at the start. When one construction fights you, with crumpled faces or a shape that won't follow the sheet, switch: more pieces, a cut instead of a bend, or a fake in the maps instead of geometry (must-do 12). Joined pieces end up as one clean surface: unite them, or delete the faces hidden inside (`modeler/standards.md` → Geometry).
- **The exploded view shows the pieces, not their construction.** It draws each piece apart and whole, as it looks on its own. A piece drawn there as one solid can still be built from several components, and is still one piece in the result.
- **Read the form from every picture:** the outline and its width profile, the depth map's slopes, the light and dark on the sheet's own shading (a highlight running along a surface marks a crest, a dark line a tuck), the 3/4 view and the close-up.

## 7. Relief and engraving into the maps

1. **UVs.** For maps painted from the build script's own materials (procedural, baked), Smart UV Project is enough. For an AI-painted atlas, follow Slash's `docs/guides/weapon-art-pipeline.md` → 2: large, upright, simple islands.
   - **The colour map is painted by ChatGPT over the UV guide**: every island filled with its material's flat colour, sent tile by tile with the sheet attached as a style reference only (RobZ's Dirty Printer: `assets/Machines/DirtyPrinter/reference/texture-tile-prompt.md`, `scripts/maps.py`). Never project, cut or crop the sheet itself onto the model: RobZ's Dirty Washer's first texture did, and its tops and hidden faces smeared into streaks.
   - **Final tintable Color map regions are light greyscale**, even when the guide gives each material its own colour. Keep fixed-colour details only where the design calls for them, under a `TintMask` or in their own appearance (`modeler/standards.md` → Colour).
   - **Every material's guide colour is far from every other's**: RobZ's Dirty Washer's grey-blue bucket next to the blue-grey panel came back painted as riveted panel. A material ChatGPT still mixes up takes its paint from one island it got right (`CLASS_SOURCE` in RobZ's `assets/Machines/DirtyWasher/scripts/maps_dirtywasher.py`).
2. **Redraw the engraving; never paste the depth map's.** ChatGPT's depth map is drawn at the sheet's resolution with soft, blurred edges, so a mask taken from it comes out ragged, wobbly and lopsided on the model (the second Ruby build). Use the sheet and `engraving_core` to see the design and where it sits, then make your own clean version: crisp edges, even line widths, symmetric where the design is, and at full resolution (`modeler/standards.md` → Resolution). Everything in the design counts: the Ruby's had a small stone set in its middle, which the third build left out.
3. Build the normal map and the paint as `modeler/standards.md` → Making relief show says.
4. **Bake pitfalls:**
   - An Emit bake into a float image tagged sRGB already holds sRGB values; encoding them again washes the colours out (the Ruby came out pink).
   - Blender saves float images as 16-bit PNG. Save the final maps as 8-bit RGB PNG (colour, normal) or 8-bit grey (roughness, metalness).

## 8. Finish

- Triangulate, check the triangle count, bake the maps and export geometry only (`modeler/roblox-export.md`).
- A reskin that plays an existing asset's clips gets the mesh, the baked maps, the overlap test against those clips and one preview image, nothing more. Per-frame renders are for new or changed clips only: Slash's Egg reskins tied Blender up for twenty minutes rendering frames the owner didn't need.
- Render every side with the baked maps and read the frames at full size: 8 directions × 3 heights plus close-ups, as Slash's `assets/Weapons/Butterfly/scripts/verify_skin.py` does. Write the same render into each asset's own scripts.
- For an asset with moving parts: the overlap test through the whole motion (Slash's `assets/Weapons/Egg/scripts/egg_clips.py` → `clipping`), and a folding part still closes.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| A view is missing or two views share a box | a crowded sheet; parts of two views touch | check `sheet_read.png`; regenerate the sheet with more space between views |
| `reference.py` or `compare.py` refuses a view | the view has no scale | pass `--known` for it, or leave it out (a close-up has its own size) |
| A part's outline is right but its place or size isn't | the exploded view was used for position or size | take both from the assembled view (step 2) |
| Outline score high, model looks crude | stopped at the blockout | step 6: refine each part beside the sheet |
| Facets read as thin grooves, or faces crumple | creases cut into a flat face, or every facet forced into geometry | rethink how the part is made (step 6); a fake in the maps may serve better (must-do 12) |
| Model too thick or too thin | thickness read from the depth map | take it from an edge-on view, the 3/4 view, the close-up or the base mesh |
| A hole in the sheet is a dent in the depth | ChatGPT draws through-holes as dark dents | trust the sheet: holes come from `trace.py`'s hole polygons |
| Colours washed out after the bake | sRGB applied twice | see step 7's bake pitfalls |
| Engraving reads raised | red and yellow read backwards | red is deepest, yellow the surface: the core sinks |
| Engraving edges ragged or blurry, lines wobble | the depth map's engraving pasted in as the mask | redraw it as clean strokes (step 7) |
| A part reads as one plain shape where the sheet has several | built as one shape from a summary width (a median or mean) | look for the components it's made of (step 6, How a part is made); compare.png's edge per row shows where the profile differs |
