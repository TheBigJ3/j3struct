# Tinting

Every skin's colour comes from `SurfaceAppearance.Color`, which Roblox multiplies into the colour map (`modeler/standards.md` → Colour). Tested in Studio on 2026-11-11.

- **White takes the tint exactly; a colour takes tint × colour.** One map gave a red, a pink and a cyan crystal by changing only the tint. Paint the main surface white and grey, and any second hue as a pale colour: it follows the player's tint instead of being fixed.
- **A tint can only darken.** Keep the map light; brightness beyond the tint comes from metalness and roughness.
- **The tint covers the whole `SurfaceAppearance`,** so parts that take their own colour are their own meshes, unless a second hue is painted through the multiply.
- **`AlphaMode.TintMask`** applies the tint only where the colour map's alpha is opaque; transparent pixels keep the map's own colour, untinted.
- **Glow multiplies too:** an emissive glow is multiplied by the colour map, so it brightens the hue painted there and can't add one (a cyan glow on a red map stays dark).
