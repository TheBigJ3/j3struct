---
factor: roblox-studs
choice: classic
picked-when: The game's models wear classic Roblox studs
requires: [platform/roblox, models/blender-modeler]
excludes: []
sources: [Drive To Steal modeler/art-direction.md (Decided, Vehicle rules), modeler/standards.md (Stud grid), modeler/building.md (4), modeler/proven-methods/classic-studs.md, modeler/constraints/vehicle.md, modeler/constraints/pet.md, assets/Pets/Chicken/, assets/Textures/ClassicStuds/]
---

Drive To Steal's look: every model wears the classic Roblox stud, laid out as one grid that fits each surface in whole repeats, one stud size per component the player sees as one piece, and every visible face covered. The rule is the stud grid, which holds for any studded asset, so it joins the modeler's standards and building steps. Which assets and surfaces wear studs is the game's own, so it stays a slot in the art direction. Drive To Steal's chicken, egg and buggy stay worked examples in its checkout, because their builders depend on their own object names and topology.

## Adds

- `modeler/standards.md` → Stud grid: a repeat is one stud plus its gap, a whole number of repeats per span, one density per visible component, every visible face covered, steps and seams in the gaps, cells fanned from their centres with tangent-plane UVs, spacing measured along the surface and across folds, checked at gameplay distance and close up.
- `modeler/building.md` → 4: the model is built on its stud cells during the blockout, and the spacing rechecked after bevels and subdivision.
- `modeler/art-direction.md` → Decided: the stud look, the Creator Store reference texture, how studded models are shaped, which surfaces wear studs, and how the silhouette carries the subject once the studs fade at distance.
- `modeler/proven-methods/classic-studs.md` and its row in the index: studded voxel construction from occupied cells, checking spacing across folds, and on curved surfaces the procedural tile, multiplied shading, meshes built on stud cells, swept edges on raised layers, surface-distance rows and caps at the same pitch.
- `assets/Textures/ClassicStuds/ClassicStuds_Data.png`: the packed procedural tile, copied unchanged from Drive To Steal (red half-strength shading, green height, blue roughness; non-colour data).

## Full-dynamic slots

- `modeler/art-direction.md` → how studded models are shaped (Drive To Steal: studded voxel by default); which assets and surfaces wear studs, and what is left smooth (Drive To Steal: everything on a vehicle except the tire rubber); the asset that shows the approved spacing once one is built.

## Choices not taken

- Drive To Steal's vehicle rules (studs everywhere but tire rubber, wheel depth, wear on the starter buggy), `constraints/vehicle.md` and `constraints/pet.md` (the chicken's cell envelope and repeats): its game's content. They are the examples in the art direction slots.
