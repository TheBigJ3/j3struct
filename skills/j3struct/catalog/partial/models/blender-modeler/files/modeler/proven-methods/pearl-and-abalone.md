# Pearl and abalone shimmer

Researched 2026-11-12: DevForum threads on pearlescent paint (2019) and holo SurfaceAppearances (2021), and Roblox's `AlphaMode` reference. The owner's direction (2026-11-12) after the Reef Karambit's first blade, which split the facets into two meshes of tilted geometry and was rejected; not yet checked in Studio.

- **Roblox has no iridescence.** A `SurfaceAppearance` has no thin-film or view-dependent colour, and one tint. A hue that shifts across a surface is painted in.
- **Use the crystal recipe** (`crystal-and-gem.md`): one clean mesh, painted facets bounded by its real edges, metal facet lines and ridge, tilt from the normal map. Never facets as geometry.
- **Second hues through the multiply** (`tinting.md`): the colour map runs from white to pale colours. White facets come out as the tint; a pale lilac facet comes out as tint × lilac, so the patchwork follows whatever tint the player picks. Choose the default tint and the facet colours together so tint × map gives the sheet's palette.
- **Soft blends from gradients in the texture:** paint gradients across the facets (aqua into lilac) rather than hard two-colour patches, for the soft pearly drift.
- **Shimmer:** metalness about 0.6, roughness about 0.2, and the facet normal map, so each facet catches a different part of the sky as the knife turns.
- **The Reef Karambit's blade (2026-11-12, Blender renders on live materials; not yet in Studio):**
  - **Tint and palette chosen together:** tint (176, 240, 244), the sheet's lightest aqua. The map runs white (light aqua) → teal (120, 228, 232) → periwinkle (140, 190, 240) → violet (160, 150, 236) → lilac (176, 170, 240), each stored as colour ÷ tint. The tint's red caps how pink the lilac can go: a lilac redder than the tint can't be reached by multiplying.
  - **Soft blend:** each pixel's place on that ramp is 55% its facet's average and 45% a slow drift evaluated per pixel, so a facet carries a gradient and neighbours differ by a step, not a jump. The drift rises toward the edge, the base of the bevel and the tip, as on the sheet.
  - **Facets:** Voronoi cells about 0.04 studs across on a 1.25-stud knife, painted separately on each side of the ridge and the bevel line so none crosses a real edge; tone 0.86 to white on top of the hue.
  - **Lines:** 10 px facet borders and a 24 px ridge band at 4096, white, metalness 1, roughness 0; facets at metalness 0.6, roughness 0.2, tilt up to 0.16 in the normal map.
  - **Read:** the patchwork reads as the sheet's pastel blade; the white borders show more than on the sheet, which draws none.
- **Not tried:** a clone of the part in a second colour with the `ForceField` material, which the 2019 thread used for a pearlescent edge colour that changes with the view.
