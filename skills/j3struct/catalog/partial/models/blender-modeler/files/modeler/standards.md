# Game asset standards

What every model built from a sheet must meet before it is shown: geometry, shading, and how small relief is made to show in Roblox. `modeler/building.md` is how to build it; material values, export and import are in `modeler/roblox-export.md`, and UVs and baking steps for an AI-painted atlas in Slash's `docs/guides/weapon-art-pipeline.md`; they aren't repeated here.

## Roblox limits

Checked on 2026-11-10 against create.roblox.com (General specifications, Texture specifications, PBR textures). Recheck if this date is more than a few months old.

| Limit | Consequence |
|---|---|
| A mesh can't exceed 20,000 triangles | split a heavier part into two meshes, or cut it |
| Geometry must be watertight, with no exposed holes or backfaces | close every opening the player could look into; never leave a single-sided sheet |
| Meshes can't have zero thickness | every plate, blade and flag has two faces apart |
| No n-gons; quads where possible | model in quads and tris, triangulate before baking (Shading, below) |
| One material, one UV set, UVs inside 0–1, overlaps allowed | one atlas per asset, unless its constraint file says otherwise |
| `SurfaceAppearance` maps repeat across UVs past 0–1 (tested 2026-11-15 on an `EditableMesh` quad with UVs to 3: the map showed 3 × 3) | a building's floor and walls take one tileable map set at a fixed studs per tile instead of an atlas (Slash's `assets/World/Lobby/scripts/build_lobby.py`) |
| `SurfaceAppearance` takes colour, normal (OpenGL, tangent space), roughness, metalness and an emissive mask (`EmissiveMaskContent`, with `EmissiveTint` and `EmissiveStrength`) | there is no height, displacement or AO map: relief shows only through the normal, roughness and colour maps. Glow goes in a fifth map, the emissive mask (below) |

### Glow: the emissive mask

Tested in Studio 0.746 on 2026-11-10.

- `EmissiveMaskContent` takes an uploaded greyscale image: white glows, black doesn't. `EmissiveTint` gives the colour and `EmissiveStrength` the brightness.
- The glow is multiplied by the colour map: it brightens the colour painted there and can't add a hue the map doesn't have (a cyan glow on a red map stays dark).
- The glow stays inside the mask's shape, with no bloom past the part's edge: the sheets' "glows only inside its own shape" comes out as drawn.
- In daylight, a strength of 5 barely tints the part; around 20–40 reads clearly as glowing. 40 is the Marketplace's cap, so stay within it.
- The mask is a fifth map at the same size (Resolution, below) on the same UVs, baked like roughness (Slash's `docs/guides/weapon-art-pipeline.md` → 3.3): white only on the glowing parts (a crystal's core, a rune, a lit edge).
- An `EditableImage` mask (`Content.fromObject`) blanks the whole `SurfaceAppearance` to untextured grey: always use an uploaded image id.

## Resolution

A sheet build is made once, so nothing in it is cut down to save compute or time. Fidelity is lost only where Roblox or the sheet sets the limit.

- **Maps at 4096².** Roblox streams textures up to 4096² in published games since 2026-01-30, and weaker devices take a lower mip on their own (Slash's `docs/guides/weapon-art-pipeline.md` → Rules at a glance). This overrides that guide's 2048 for sheet builds; an asset's constraint file may set its own size.
- **Bake supersampled, on the GPU.** Bake into an 8192² float image with enough Cycles samples that edges come out clean (64 or more), on the Metal GPU (`compute_device_type = "METAL"`, `scene.cycles.device = "GPU"`; the Ruby's CPU bake took 41 minutes), then downsample once to 4096 with a box or Lanczos filter, dither, and save as 8-bit. Procedural detail (an engraving's strokes, grain) is evaluated at the bake's full size, never read from a smaller raster.
- **Curves as smooth as the triangle budget allows.** Rings, bands, bezels and caps get the segments that keep them round in a close first-person render (48–64 round a grip), within the budget below.
- **Renders for checking at full size.** Previews are at least 2× the size they're viewed at, with enough samples that no noise is mistaken for a surface fault.
- **The sheet is the one limit that stays.** Its pixels set how finely an outline can be measured (about 567 px per stud on the Ruby Bayonet). Upscaling it adds no information; trace.py already measures its edge to a hundredth of a pixel.

## Colour: tinted in Roblox

Every model's tintable colour is authored in light greyscale, so Roblox can change its colour without replacing its texture. This holds for every asset, not only skins (Drive To Steal's rule, grown from Slash's mono skins).

- **Paint tintable Color map regions in greyscale.** Keep the brightest areas near white and the surface's shading and detail in grey. `SurfaceAppearance.Color` multiplies the map, so dark values stay dark and a coloured map limits the colours a tint can reach. The normal, roughness and metalness maps keep the material's relief and finish.
- **Choose colour groups deliberately.** One `SurfaceAppearance.Color` tints the whole appearance. Use a `TintMask` for a tintable region beside fixed-colour details, or separate meshes and appearances where colours change independently. Don't split a continuous piece just to colour it when a mask does the job (`modeler/proven-methods/tinting.md`).
- **A tint can only darken.** Anything meant to read brighter than its colour (a glint, a lit edge) comes from metalness and roughness, not the map.
- **Metal never ends near white.** Near-white steel renders as a blank white shape in Roblox, whiter still in thumbnails and item viewports, and white detail on it (frost, icing) vanishes. Paint it a step darker and set its tint in Studio until it reads as metal in both the world's light and the item light (`modeler/proven-methods/shiny-metal.md`).
- **Preview several tints**, a light one and a saturated one, and check that fixed details and seams stay right. The report gives each group's default tint RGB, so Studio gets the same values.

## Triangle budget

- The guideline is under 10k per weapon (Slash's `docs/guides/weapon-art-pipeline.md`), unless the asset's constraint file sets a budget; a detailed paid skin may reach about 15k, because few players own it. Every mesh stays under 20k.
- Spend triangles on the silhouette and on facets the sheet shows. Never trim visible detail to hit a number; do cut faces the player can't see (a cup's floor under its eggs, the inside of a closed handle).
- Report the count with the result.

{{APPEND studs}}

## Geometry

- **Every edge has a reason:** it shapes the silhouette, it is a facet line on the sheet, it holds a shading break, or it is a UV seam. Delete edges that do none of these.
- **Density follows curvature:** more edges where the surface bends, big faces where it is flat.
- **Curves keep their silhouette:** a normal map can't change an outline, so round parts get enough sides that no corner shows in a first-person render. Small pins and buttons can use fewer than big rings.
- **Clean surfaces:** no T-junctions, doubled faces, gaps, flipped faces, loose vertices or faces hidden inside another part.
- **Thicknesses read at game distance:** a themed weapon keeps the real weapon's slim proportions, and its blades come to a thin edge with a centre ridge. But a cross-section that is true to life looks like paper in Roblox, so thicken it until it reads (Slash's `docs/guides/weapon-art-pipeline.md` → 1).
- **A raised inlay stands well proud.** First person sees a blade almost edge-on, so a thin inlay lying close to the face breaks into slivers and shards. The Ruby Bayonet's engraving read solid only at 0.0155 studs proud, about 1% of the knife's 1.45-stud length, found by raising it step by step in Studio on 2026-11-11. Its walls run down into the blade, so there's no gap under it.
- **Parts that move are their own objects**, with the origin on the hinge. Parts that touch must not show through each other in any pose (overlap test: `modeler/building.md` → 7).

## The style

The look is `modeler/art-direction.md`'s. Big facets that shape the silhouette are geometry with sharp borders (below), so they shade flat under any light; small facets may be geometry or faked in the maps, whichever reads better.

- **No part is left as its primitive.** Every part has the profile, bands, bevels and facets its sheet views and close-up show.
- **Gems read as cut.** A gem blade or stone shows crisp facets that each catch light differently, never a smooth body with lines drawn on it. Whether the facets are geometry, the normal map, the material or a mix is the modeler's choice; the result is what's judged.
- **The bar:** put the model's render beside the sheet at the same angle. Someone seeing the two must take them for the same object, not a rough copy of it.

## Shading

- **Smooth by Angle, plus Mark Sharp on every facet border and crisp edge.** Smooth shading across a facet border blurs the facet into a curve.
- **Weighted Normal modifier** (Face Area, Keep Sharp) on bevelled hard-surface parts, so large flat faces shade flat and the shading bends only across the small bevel faces. It adds no geometry.
- **Every sharp edge is a UV seam.** A hard edge inside one UV island bakes a visible line along it. A seam without a hard edge is fine.
- **Triangulate before baking** (a Triangulate modifier, Keep Normals) and export the same triangles. A quad split the other way at export puts X-shaped smudges in the normal map.
- **Small bevels on edges that catch light.** A bevel narrower than about one texel at the map's size bakes to nothing, so make it wider than real.
- **Clean faces in plain grey.** Render the model plain grey, solid, under flat studio light, from the side and a 3/4 angle. No crumpled patches, pinched corners, dents or streaks across a face. They come from n-gons bent out of plane, booleans left unrepaired, and long thin triangles fanning from one vertex. A face that should be flat is planar; a curve has evenly spaced loops.

## Making relief show

Engravings, piping, rivets, grain: anything the depth map paints red to yellow, or too small to model.

1. **The normal map records slope, not depth.** A cut with straight walls bakes only two thin lines. Give the walls a slope: the yellow rim of the depth map's engraving is that slope, and the red core is the floor. How deep the cut goes changes nothing in the normal map, so keep the height mask shallow and the slope wide.
2. **Make it bigger than real.** Detail under one pixel at the map's size disappears, and the weapon is seen at arm's length and smaller. Cut lines at least a few pixels wide in the 4096 map.
3. **Bake the height into the normal map:** height mask → Bump node at low strength → bake Normal, Tangent space (Slash's `docs/guides/weapon-art-pipeline.md` → 3.4, option 2).
4. **Paint it too.** At our map size, a height mask alone read flat on the Gingerbread's piping. Small relief also gets its shading in the colour map: a darker, tinted cavity inside cuts (sepia or the material's own darker hue, never black), and a lighter lip on raised edges. Where the art direction paints soft shading on big forms (RobZ: ambient occlusion, a top-to-bottom gradient and edge highlights), the colour map carries both.
5. **Separate it in roughness.** A filled engraving is rougher than the polished metal around it; a raised polished lip is smoother. A roughness change shows from more angles than a normal map, which fades when the light is head-on.
6. **Clean lines.** An engraving's strokes have crisp edges of constant width, straight where the design is straight and mirrored where it is symmetric. It is drawn from vector strokes at the map's size, never traced or thresholded from the AI depth map, whose blurred edges come out ragged on the model.
7. **No banding.** An 8-bit normal map steps on slow gradients (a dome, a soft bevel): bake into a float image and add a little noise before saving it as 8-bit PNG.

## Proven methods

Ways to get a look that have been tested in Studio or researched (crystal and gem facets, shiny metal, frosted ice, pearl shimmer, tinting) live in `modeler/proven-methods/`. A build starts from them before inventing its own.

## Before showing

- `compare.py`: no red or blue left that the sheet explains (the back view's unmirrored blade excepted), and the progress strip ends on its best row.
- Side by side with the sheet at its own view, its 3/4 view and its close-up: every part matches in shape, profile, bands, facets and bevels (The style → The bar).
- The plain-grey shading check (Shading → Clean faces).
- Renders from every side with the baked maps, read at full size. Look for marks that start or stop at a polygon edge, slivers, colour on the wrong part, and seams.
- A flat grey world render, to tell lighting apart from texture.
- Triangle count per mesh, the overlap test for moving parts, and a folding knife still closing.
- No blood or gore in any map, sheet or picture: no red drips, pools or spatter, no raw flesh. Roblox moderation gave the owner an account warning over Slash's Skewered Butterfly's colour map, and moderated images also break in game. Food reads cooked; stains read as dirt, grease or rust, never red liquid.
- No visible coplanar overlaps: `modeler/tools/overlaps.py` lists none outside faces hidden inside another solid. Pieces meet end to end instead of crossing (RobZ's Dirty Washer's soap dish rails and bars flickered in Studio).
