# Roblox export and import

How a modeled and textured asset gets from Blender into Studio, and which maps go on which part. Building it is `modeler/building.md`; read this before exporting or importing any model. The asset's constraint file overrides the weapon defaults here (units, orientation, part settings, map size).

## Roblox facts that drive every rule

Checked on 2026-10-30 against the sources at the end. Recheck them if this date is more than a few months old.

| Fact | Consequence |
|---|---|
| A `MeshPart` shows its look through a `SurfaceAppearance` with four maps: `ColorMap`, `NormalMap`, `RoughnessMap`, `MetalnessMap`. | Every asset ships those four maps (metalness can be a flat image). |
| Since 2026-01-30, textures stream up to **4096²** in published games; weaker devices get a lower mip automatically. | Author at **2048²**. Viewmodels are close enough to show it. Never ship at 1024 "because that's the limit"; it no longer is. |
| Normal maps must be **OpenGL, tangent space**. | Blender bakes OpenGL natively. Never use a DirectX normal map (green channel flipped) without inverting green. |
| One UV set per mesh, all UVs inside **0–1**. Overlapping UVs are allowed. | No tiling UVs and no second UV channel; re-unwrap anything that tiles. |
| One material per mesh. | A part with two looks (steel + wrap) is either two meshes, or one mesh whose atlas paints both. |
| From 2026-06-16 the importer converts metres at **25:7 studs per metre**. `Scale Unit = Studs` is unchanged. | Model at real size in metres and import with `Scale Unit = Meter`, unless the constraint file builds in studs (1 Blender unit = 1 stud, `Scale Unit = Studs`). |
| Studio's importer only turns **image** maps into a `SurfaceAppearance`, splits a packed glTF metallic-roughness image into two, and re-encodes everything. | **Don't let the importer handle textures.** Import geometry only; upload the four PNGs yourself and plug them in (below). |
| A Blender FBX rig (metres, `apply_unit_scale` on) through Import 3D with Rig Type Custom and Scale Unit Meter came in **28× too big**: centimetres read as studs (2026-11-08, Slash's OTTAH rig). | Scale the Model to its intended height with `Model:ScaleTo`, keeping the root bone in place. Blender −Y front lands on Roblox −Z. |

## Materials

PBR only looks real if values are physically plausible:

| Surface | Color map (sRGB) | Metalness | Roughness |
|---|---|---|---|
| Bare / polished steel | light neutral grey, ~170–220 | 1 | 0.2–0.4 |
| Honed edge | lighter, ~200–235 | 1 | 0.15–0.3 |
| Blackened / coated steel | dark grey, ~40–70 | 0 (the coating is not metal) | 0.45–0.7 |
| Brass | warm yellow, ~(220, 185, 110) | 1 | 0.3–0.5 |
| Wood, cloth, rubber, plastic | the real colour, never below ~30 or above ~240 | 0 | 0.6–0.95 |

The classic failure is **dark color + metalness 1**: Roblox renders it nearly black, like plastic in a cave. Dark metal is either a coating (non-metal, dark colour) or bright metal with high roughness.

**Glass** (the Broken Bottle): opaque glass with soft fixed highlights painted into Color, low roughness (~0.075, fracture faces ~0.3), metalness 0. In Studio leave Material as imported, Transparency 0, Reflectance 0; don't use Roblox's Glass material. A see-through version needs an outer-wall-only mesh, alpha in the color map with `SurfaceAppearance.AlphaMode = Transparency`, and Part Transparency ≥ 0.02, and still sorts poorly against other see-through objects.

## 4. Export from Blender

1. Leave the Triangulate modifier on, so the exported mesh matches the bake.
2. Select the asset's part objects only (not cameras, lights or the high-poly).
3. File → Export → **glTF 2.0 (.glb)**:
   - Include: Limit to *Selected Objects*.
   - Transform: **+Y Up** on.
   - Data → Mesh: Apply Modifiers on, UVs on, Normals on.
   - Data → Material: **Materials: Placeholder** (no images; textures go in separately).
   - Animation: off (clips go in separately, as KeyframeSequences).
4. Save in the asset's folder as `<Name>.glb`, named exactly as the code names the asset.

## 5. Import into Roblox Studio

1. Open the {{PROJECT}} place. **File → Import 3D** (or Avatar / Model tab → Import 3D) and pick the `.glb`.
2. In the importer:
   - File Geometry: **Scale Unit = Meter**, Scale Factor 1.
   - **Set Pivot to Scene Origin** on, **Use Imported Pivot** on.
   - **Merge Meshes off** (each part stays its own `MeshPart`).
   - Make Double Sided off, Add to Workspace on; Anchored as the constraint file says.
   - Check the preview: part names match Blender, triangle count is what you expect, no warnings.
3. Import. Studio uploads the meshes under the place's owner and adds a Model with one `MeshPart` per object.
4. **Check orientation** at the origin against the asset's constraint file (Slash's weapons: handle along +Y, tip up, cutting edge toward the parts' **−Z**, Studio's Front face, flats ±X). Studio's importer has been seen to turn glTF files 180° about Y.
   - The mesh is exported unrotated, in the sheet's own orientation. How a held asset is held and which way it faces is set in Roblox by moving and rotating the part it is held by (Slash's `Grip`), and its rigging (that part, welds, holds) is done in Roblox too. The importer's turn is undone the same way. Never bake a facing turn into the mesh, and keep viewmodel-camera maths and first-person renders out of build and export scripts (Slash's Trophy: a 33.7° turn baked into the mesh was thrown out).
   - An asset nobody holds is turned as a whole Model in Studio.
5. On every `MeshPart`: the settings the asset's constraint file lists. Slash's viewmodel weapons: `RenderFidelity = Precise` (viewmodels are always close), `CollisionFidelity = Box`, `CanCollide` / `CanQuery` / `CanTouch` off, `Massless` on, `DoubleSided` off.
6. Later changes to the mesh: re-export the `.glb`, then right-click the model → **Reimport**. Reimport has been seen to drop the meshes' welds and reset their CFrames and orientation; check every weld, the part positions and the facing afterwards, and that the stored model is still where the game looks for it.

## 6. Apply the textures

1. Only once {{OWNER}} has imported the mesh, upload the four PNGs: **Window → Asset Manager → Bulk Import** (or right-click Images → Add Images). Uploads are stored at full resolution. New images can take a few minutes to pass moderation before they render.
2. Right-click each image → **Copy Asset ID**.
3. Insert a `SurfaceAppearance` into **each** `MeshPart` (parts that share one atlas all get the same four ids) and set:
   - `ColorMap` = `rbxassetid://<Color id>`
   - `NormalMap` = `rbxassetid://<Normal id>`
   - `RoughnessMap` = `rbxassetid://<Roughness id>`
   - `MetalnessMap` = `rbxassetid://<Metalness id>`
   - `AlphaMode` = Overlay (default) unless it's see-through glass.
4. Leave `MeshPart.TextureID` empty.
5. Judge it properly: File → Studio Settings → Rendering, **Quality Level** and **Edit Quality Level** at maximum. If 2048 maps look no sharper than 1024 in Studio, turn on File → Beta Features → *4k Texture Rendering* and restart (published games already have it). Textures stream in: the first second is blurry; that is not the texture.
6. Compare side by side with the Blender preview; differences in roughness or brightness are fixed in the maps, never with Part `Color`, `Reflectance` or `Material` overrides.

### When it looks wrong in Studio

A freshly imported model that reads too dark, bluish or flat gets these checks in order, before any map or tint changes. Change the art only if the item light still shows it wrong (Slash's Gingerbread Karambit took many rounds blaming mips, UVs and normals before one roughness map turned out not to have loaded).

1. **Every uploaded map loads.** Read each id back with `AssetService:CreateEditableImageAsync(Content.fromUri(id))`: an upload can return an id that later fails to load. A part whose roughness map failed renders dark and sky-tinted while parts sharing the other maps look fine.
2. **Judge colour in the game's item light**, its thumbnail or its inventory viewport, not on a model floating in the workspace, whose flat faces sit edge-on to the sun and read near black.
3. **Test `SurfaceAppearance` changes on a fresh instance.** Edits in place in Edit mode don't refresh reliably: destroy it and create a new one with every property set before parenting it.

## Mappings: which maps go on which part

- A Slash skin's Roblox maps are `Textures/Roblox/<Part>_Color.png`, `_Normal`, `_Roughness`, `_Metalness`, at 2048², one set per geometry group. Each mesh in the exported `.glb` is one colour group and becomes one `MeshPart` with its own `SurfaceAppearance`, so `<Part>` is the mesh name.
- Slash's Ruby Bayonet (`assets/Weapons/Bayonet/Skins/Ruby/`): meshes `Blade`, `Engraving`, `Gems`, `Gold`, `Grip`; maps in `Textures/Roblox/`; `Textures/Roblox/parts.json` lists each part's maps and its extra settings.
- `parts.json` settings: `color` is the tint for `SurfaceAppearance.Color` (multiplies the grey colour map); `emissive` is the glow mask (`EmissiveMask`, `EmissiveStrength`, `EmissiveTint`) for glowing parts.
- Gold uses the shiny-metal settings in `modeler/proven-methods/shiny-metal.md`: metalness 1, roughness low, tint 255, 165, 50, and a full-white glow mask at strength 1.5 with tint 245, 111, 0.
- **Map size:** the Roblox facts above say author at 2048²; `modeler/standards.md` → Resolution says 4096² for sheet builds. The asset's constraint file decides.

## Sources for the Roblox facts

- [Texture specifications](https://create.roblox.com/docs/art/modeling/texture-specifications): formats, OpenGL tangent-space normals, single UV set in 0–1, one material per mesh.
- [4k Texture rendering](https://devforum.roblox.com/t/studio-beta-4k-texture-rendering/4144950): up to 4096² through texture streaming; live in published experiences since 2026-01-30.
- [Importer custom scale factor and unit conversions](https://devforum.roblox.com/t/more-control-over-importer-custom-scale-factor-and-updated-unit-conversions/4644371): 25:7 studs per metre from 2026-06-16; Studs unchanged.
- [Blender export guide](https://create.roblox.com/docs/art/blender): export and importer settings.
- [Substance Painter overview and PBR creation (Roblox Staff)](https://devforum.roblox.com/t/substance-painter-overview-setup-and-general-pbr-creation/2884177): four-map SurfaceAppearance set, OpenGL normals, smoothing before export.
- [Trim textures (Roblox Staff)](https://devforum.roblox.com/t/trim-textures-3d-modeling-and-unwrapping-trim-sheets/3171223)
- [Baking high-poly features into a normal map](https://devforum.roblox.com/t/baking-high-poly-features-into-normal-map-blender/2026322)
