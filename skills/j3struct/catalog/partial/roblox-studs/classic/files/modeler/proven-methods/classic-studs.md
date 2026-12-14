# Classic studs on voxel and curved meshes

How to give a model the classic Roblox stud in Blender while keeping to `modeler/standards.md` → Stud grid. Worked out on Drive To Steal in December 2026 and checked in Blender renders. Whether the finish holds up in Studio isn't recorded yet: bake it and check it there on the first asset that uses it.

Paths below that name Drive To Steal are read from `~/Documents/RobloxGames/Drive To Steal`. Take the method from them, never their numbers.

- **The chicken** (`assets/Pets/Chicken/`, built by `scripts/build_chicken.py`) is the studded voxel example.
- **The Grasslands Egg** (`assets/Eggs/GrasslandsEgg/`, built by `scripts/build_grasslands_egg.py`) is the curved one. At its stepped border the grass grid has 26 repeats round a full ring and the earth grid 52. The script builds the shell straight from its profile curve and sweeps the raised grass edge as its own strip. `previews/CornerComparison.png` shows the default rounded edge beside `--tight`, with the same stud spacing.
- **The StarterBuggy**, from 2026-12-11, is kept in `~/Documents/RobloxGames/Drive-To-Steal-backup-2026-12-12.tgz` under `Drive To Steal/assets/Vehicles/StarterBuggy/`: see `stud_finish()` in `scripts/build_buggy.py`.

## Studded voxel

- **Build from occupied cells.** The chicken's builder stores which cells are filled and emits only the faces that border empty space. Each exposed square gets a centre fan and one repeat.
- **One repeat per component, cells cut to fit.** The chicken's head and body share a 0.208-stud repeat; the raised wings use 0.104 on their broad faces, step walls and undersides. Cut cells from the silhouette to fit the grid. Rounding each row on its own changed the gaps on the old chicken, even though the squares stayed the same size.
- **Check a fold by unfolding it.** Unfold the two faces round their shared edge and measure between stud centres in that plane; the straight line through the corner understates the spacing. The builder checks every shared edge before bevelling and counts the centres that survive afterwards. Then look at the assembled model (`previews/High.png`) for rows an attachment covers.

## Curved surfaces

Group surfaces by the pieces a player can tell apart on the assembled model, and give each group one physical pitch. Count one stud plus its padding as one repeat. On tapers, round the circumference divided by the pitch to a whole count, keep the square's physical size fixed and spread the small remainder across the gaps. Change density only at a distinct component boundary, like the egg's raised grass over dirt.

- **The tile.** A seamless procedural tile of raised squares with rounded corners. The buggy's script makes a 32 × 32 px tile and repeats it 64 × 64 into a packed 2048² image whose channels hold painted shading, height and roughness variation. `assets/Textures/ClassicStuds/ClassicStuds_Data.png` is that image: non-colour data, red the shading at half strength (double it for the multiplier), green the height, blue the roughness. It is a working texture for Blender, not a Roblox map to upload.
- **Shading over the existing paint.** Copy each underlying material and multiply its colour by the stud shading, so paint and graphics stay. The height channel drives a bump and the finish channel a small roughness change. The buggy used bump strength 0.67 and distance 0.014; tune them to the model's scale.
- **Rows in surface coordinates.** Adjacent broad panels share one physical pitch, so the rows line up across them: the buggy's shared `deck()` mapping runs over the body and the hood.
- **Build the mesh on the stud cells.** The egg puts a ring vertex on each cell edge of the rows above and below, adds more per cell where a ring needs them to stay round, and fans each cell from a centre vertex. Each cell's UVs are its vertices projected onto the plane tangent at that centre, scaled to one cell, so every stud is a flat square, even on the 6-stud ring under the top cap. The earlier build cut its rings to about `28·√radius` vertices and stitched them with thin triangles, and studs bent wherever a triangle edge crossed them. The fans cost triangles: 4,674 for the egg with its swept edge, up from 2,040.
- **Sweep a raised layer's edge.** Run a profile along the layer's stepped outline: a short wall, then a quarter round onto the top, with mitred corners. The wall's bottom corners take the wall's own normal, so the surface below stays smooth and the edge stays crisp. The first egg rounded its grass edge with a Subdivision Surface and kept only the original vertices, which left a wobbling edge, pinched step corners and long fan triangles that smudged the shading.
- **Curves by distance along the surface.** On curved strips, add up the distance along the surface instead of projecting a flat grid through the curve. Closed profiles fit that distance to a whole number of repeats, with the seam at a natural break (the buggy's `path()` and `fit()` for fenders and lofted parts).
- **Caps, side walls and narrow returns at the same pitch.** Centre a whole stud on a narrow face and take up the difference in the padding. Inspect each piece alone and assembled, from above and below, and check that every exposed face carries the pattern, including faces revealed when parts move.
- **Check every side under a rotating light** for stretched or clipped rows, blank bands, visible seams and collapsed UVs, and that nearby parts and decals line up. Keep the UVs inside 0–1, and assert it when they're assigned.

The mapping code depends on each example's object names, topology and material slots: read it for the method, and write the mapping for each new model. A live procedural material is baked into the four maps before export, like any other look (`modeler/building.md` → 7).
