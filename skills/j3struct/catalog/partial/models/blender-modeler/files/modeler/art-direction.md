# Art direction

The look of every mesh in {{PROJECT}}: its shapes, its textures and its condition. Decisions are {{OWNER}}'s unless marked "Claude's proposal". The reference image is {{FULL: the sheet or image every mesh is checked against, e.g. RobZ: the Dirty Washer's sheet}}.

## Decided

- {{FULL: the look's decisions, each with who made it and why, e.g. RobZ: one look for every mesh, stylized PBR, low poly in shape count but never flat low poly; not photoreal; condition follows tier, so the lowest tier is the most worn}}
{{APPEND look}}

## Shapes

- {{FULL: the shape language, e.g. RobZ: simple primitives, chunky and a little exaggerated so every part reads at 20–60 studs on a phone, every edge bevelled, large flat facets on big surfaces, round parts 6 to 12 sides, small detail never geometry, one or two oversized signature parts per asset}}

## Texture

- {{FULL: how surfaces are painted, e.g. RobZ: stylized PBR with a hand-painted look; soft ambient occlusion, a top-to-bottom gradient and edge highlights in the colour map; wear as clean graphic shapes, never photo textures or noise; roughness keeps materials apart; chunky normal-map detail}}
- **Glow stays inside its shape** (`modeler/standards.md` → Glow).

## Palette

The maps stay light greyscale and the tint gives the colour (`modeler/standards.md` → Colour), so the palette is a list of default tints.

| Colour group | Default tint |
|---|---|
| {{FULL: one row per colour group with its default tint, and any fixed-colour detail painted under a `TintMask` with its colour, e.g. body paint, trim, glass, a fixed decal}} | |

<!-- guidance, removed when written:
- Add a "Creature motion" section only if the game has animated creatures: how its creatures move, on top of `modeler/animation.md`, e.g. Drive To Steal: reactive rigs and a spring feel, the body compressing and rebounding over planted feet, loose parts on their own controls so the roots stay attached while the tips lag, overshoot and settle, a quiet idle stance with brief species-specific gestures of curiosity, flex concentrated toward free tips so the voxel silhouette holds.
- Add a "Condition ladder" section (a table of stages: shape, paint and wear, metal, glow) only if an asset's tier or rarity changes how worn or refined it looks, as in RobZ.
-->

## Making a model in this style

- The sheet prompt (`modeler/prompts/sheet.md`) carries this look in `STYLE`.
- **Attach no realistic render as the design:** the sheet copies an attached image's look. Attach only in-style images, or none.
- Check every sheet against the reference image. A sheet that reads off-style is regenerated.
- The build follows the sheet's bevels and facets (Shapes); the maps reproduce its painting (Texture).

## Open

- {{FULL: what about the look is still undecided}}
