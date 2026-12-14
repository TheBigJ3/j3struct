# Proven methods

How to get a look in Roblox, tested in Studio or researched, so a build starts from what already works instead of inventing it again (`modeler/building.md` must-do 12). Each method says what it was tested on and when, and whether it was checked in Studio. Pick by what the sheet shows: a method is where a similar surface starts, not a rule for when to use it, and it is tried on the model before it's trusted. A new method that works gets its own file here, and a test that changes one updates its file.

| File | Use it for |
|---|---|
| `tinting.md` | colour from `SurfaceAppearance.Color`: white takes the tint, a colour takes tint × colour; `TintMask`; glow multiplies too |
| `crystal-and-gem.md` | crystal blades and cut gems: painted facets on a clean mesh, metal facet lines and ridge (the tested recipe) |
| `shiny-metal.md` | gold and steel that reflect: metalness 1, roughness near 0, the tested Ruby gold and its glow |
| `frosted-ice.md` | opaque ice with painted depth and frost |
| `pearl-and-abalone.md` | a pearly shimmer and a second hue on one tinted mesh |
| `branching-tubes.md` | coral, vines, roots, tentacles: a vertex line with a Skin modifier and a Subdivision Surface, stretched over the part it lies on |
{{APPEND methods}}
