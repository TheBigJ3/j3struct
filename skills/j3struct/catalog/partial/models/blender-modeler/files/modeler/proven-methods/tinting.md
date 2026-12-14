# Tinting

Every model's tintable colour comes from `SurfaceAppearance.Color`, which Roblox multiplies into the colour map (`modeler/standards.md` → Colour). Tested in Studio on 2026-11-11.

- **White takes the tint exactly; a colour takes tint × colour.** One map gave a red, a pink and a cyan crystal by changing only the tint. Paint tintable regions in light greyscale for the widest range of colours; a pale colour instead gives a second hue that follows the tint.
- **A tint can only darken.** Keep the map light; brightness beyond the tint comes from metalness and roughness.
- **The tint covers the whole `SurfaceAppearance`,** so colours that change independently need separate appearances. A `TintMask` keeps fixed-colour details inside the same mesh.
- **`AlphaMode.TintMask`** applies the tint only where the colour map's alpha is opaque; transparent pixels keep the map's own colour, untinted.
- **Glow multiplies too:** an emissive glow is multiplied by the colour map, so it brightens the hue painted there and can't add one (a cyan glow on a red map stays dark).
