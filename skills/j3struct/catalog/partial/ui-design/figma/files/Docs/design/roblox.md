{{IF platform/roblox}}# Designing UI for Roblox

What a Figma design must be for Roblox to draw it, and how the picked design is built in Roblox. How the design work is done: `Docs/design/AGENT.md`. When a rule here and a screen's brief disagree, ask {{OWNER}}.

## The screen brief

A new screen starts from its brief, kept in {{FULL: where screen briefs live, e.g. a section per screen in `Docs/systems/interface.md` (Slash kept one file per screen in `docs/ui/briefs/`)}}. Anything left blank is asked before designing.

| Part | Says |
|---|---|
| Purpose | what the player gets from the screen, and when they see it |
| When it's on screen | the game situations, and which key or button opens and closes it on PC, gamepad and mobile |
| Layer | HUD (always there, never blocks input), Menu (full screen, one at a time), Modal (over everything) or Toast (brief) |
| Data it shows | each element, its data, and how often it changes |
| What the player can do | each action and what it means |
| States | the list in What every screen hands off → Every state, with what doesn't apply crossed off |
| Placement | where it lives on the screen, what it must never cover, how big it may get |
| Icons and art | each asset's name, subject, and whether it exists |
| Motion | feel in three words, each moment with its trigger, importance, hold, retrigger and sound beat, and which moments can overlap |
| References | game UI {{OWNER}} likes, and what to take from each |
| Don'ts | anything to avoid on this screen, on top of the Look |

## How Figma becomes Roblox

The picked design is built in Roblox by hand, piece by piece, reading the layers' numbers (Building it in Roblox, below). Roblox UI is a tree of objects, much like Figma layers.

| Figma | Becomes in Roblox | Notes |
|---|---|---|
| A screen's top-level frame | a `ScreenGui` | one per screen; covers the whole display |
| Frame or rectangle with a fill | a `Frame` + `UIStroke` + `UICorner` | one fill, one stroke, corner radius, optional clipping |
| Ellipse | a `Frame` with full corner radius | only perfect circles and ovals; no arcs or pie slices |
| Linear gradient, drop shadow | `UIGradient` (stops padded to 0 and 1), `UIShadow` | |
| Text layer | a `TextLabel` | one font per layer; never `TextScaled`; a fixed-width text gets `TextTruncate.AtEnd`; a text stroke is a `Contextual` `UIStroke` |
| Image fill, or anything marked for export | an `ImageLabel` showing an uploaded PNG | Images, below |
| Button component | an `ImageButton` or `TextButton` | needs its interaction states as variants |
| Frame that scrolls | a `ScrollingFrame` | marked on the spec card |
| Auto layout | `UIListLayout` + `UIPadding`; hug → `AutomaticSize`; fill → `UIFlexItem`; order → `LayoutOrder` | Layout, below |
| Constraints | `AnchorPoint` + `Position`: left, right and centre keep that edge or centre in offset; stretch and scale use scale | |
| Layer order | draw order | higher in the layer panel is drawn on top |
| Layer name | the object's name, which code uses to find it | Naming, below |
| Rotation | `Rotation = −rotation`, on the unrotated box around the same centre | Figma turns counter-clockwise, Roblox clockwise |

- **Layer names are part of the contract:** code finds elements by their names and paths (`AmmoPanel/Count`). Renaming a layer after hand-off breaks the game.

## What Roblox can draw

Anything in the right column is exported as an image (Images, below) or redesigned. Never leave an unsupported effect on a layer that is meant to be built.

| Native: build it in Figma as normal | Not native: export as an image or don't use |
|---|---|
| One solid fill per layer | Several fills stacked on one layer |
| One **linear** gradient fill (colour and opacity stops, any angle) | Radial, angular and diamond gradients (radial and conic were a Studio beta that couldn't be published, checked October 2026) |
| Corner radius, different per corner | Chamfered or cut corners, polygons, stars, custom vector shapes, boolean shapes |
| Strokes: solid or linear gradient; inside, centre or outside, plus an offset; round, bevel or miter joins; several stacked strokes on one frame | Dashed strokes, per-side stroke widths, more than one outline on a text layer |
| One drop shadow per layer, following the layer's rectangle and corner radius | Several shadows, inner shadows, shadows that follow text or an image's shape; layer blur, background blur, glass |
| Layer opacity | Blend modes other than normal |
| Rotation | Skew, perspective, 3D transforms |
| Rectangular clipping, also rounded | Masks with custom shapes; clipping inside a rotated frame |
| One font family per text layer, with mixed bold, italic, colour and size inside it | Letter spacing, text on a path, variable-font axes |
| A text outline (uniform stroke), a linear gradient on text | Text shadows, text with image or texture fills |
| Images (uploaded PNGs), recoloured by one tint that **multiplies** | SVG (every icon is a PNG); a tint that brightens, or recolours only part of an image |
| Progress that grows in a **straight line**: a bar whose width changes, or a hard-edged reveal sweeping straight across an image | Progress that sweeps around a **curve**: circular loaders, clock wipes, arcs that fill |

- **Opacity on a parent changes only its own fill,** not its children's, unless the developer uses a container that costs performance. Set the look on each layer. Animating a whole group's opacity is fine; code handles fades.
- **Lines are thin rectangles.** Arrows and curves are images.
- **Circular progress is built from straight pieces,** each an image rotated into place, lighting whole or filling in a straight line along its own length.
- **Show every tinted state as Roblox draws it:** the white master multiplied by the token. A darker or lighter in-between colour the multiply can't make needs its own token (ask {{OWNER}}) or its own image.
- **An image that changes size in an animation scales uniformly,** outline and thickness included. A state with other proportions is a second image.
- **Anything that stretches with a shaped end** (a chevron-ended bar, a chamfered row) is a 9-slice with the shaped end inside a corner slice.
- **A drop shadow follows the layer's box,** so a shadow that follows a cut corner or a silhouette is part of the exported image.
- **No effects on the screen frame itself.** Effects belong on the layers inside it.

## Screens, sizes and safe areas

- **Frame: 960 × 540** on every device (`organization.md` → Frames). The game scales the whole layout with the screen's height, so design in exact pixels on that frame.
- **Constraints on every layer** outside auto layout, so the developer knows which edge it is pinned to when the aspect changes (16:9, 16:10, 21:9, 4:3). Scale only for full-screen backgrounds and dividers.
- **Keep clear of Roblox's own UI,** drawn as design-only layers (Naming):
  - **Roblox's controls, top-left corner only.** Roblox keeps a short row of round buttons there (the menu button, then, by app version and settings, a pill with menu, chat and voice, and the Shop bag), and how many show differs per player. Draw `_RobloxControls` at the widest version: x 0–210, y 0–41 on the 960 × 540 frame (Slash measured 300 × 58 screen px at 1080p, grown to cover smaller screens, where Roblox's buttons keep their size while the layout shrinks). Nothing goes inside it.
  - **The rest of the top edge is free.** Line a top element's centre up with Roblox's buttons or sit lower. An element directly beside the controls is marked **follows the controls** on the spec card, because the game moves it when the controls are wider.
  - **Phone notch and home bar:** about 6% of the width clear at the left and right, and 5% of the height above the bottom (Slash: 48 and 20 pt on an 844 × 390 phone).
- **Readable over the 3D world:** HUD text and icons sit over a scene that is bright sky one moment and a dark interior the next. Every HUD element gets a backing plate, an outline or a shadow; check every HUD state over a bright and a dark `_Backdrop`.
- **Smallest text:** {{FULL: the smallest text on the 960 × 540 frame, PC and phone, e.g. RobZ's smallest is 11 (key tabs); Slash set 14 px on PC at 1080p, the same as 7 here, and its code raises any text under 12 screen px}}.
- **Touch targets at least 44 design px.**
- **Judge phone size on a real phone.** Studio's device preview shows a phone's pixels inside a desktop window, so the layout looks smaller there than in the hand. The preview is for overlap, alignment and the safe area only; never enlarge a phone layout because a preview looks small (the owner checks size on a real phone).

## Layout

- **Auto layout is the way** to arrange rows and columns; direction, gap, padding, alignment, wrap, hug, fill and space-between carry over to a list layout.
- **No absolutely positioned children inside an auto layout frame,** except in a frame with a single auto-layout child (a hugging label), which may hold layers that follow it: a plate set to stretch behind the label, a strike line across a price. Roblox's list layout would move every child, so that frame is built without one.
- Grids use uniform cells. Three levels of nested auto layout is a lot.
- **Code-driven elements** (a marker that follows a player, a line that moves with spread) are drawn at one representative position and listed as code-driven on the spec card.
- **Groups pinned, everything inside flows.** Overlaps come from elements placed at fixed positions beside each other: text grows, a fixed neighbour doesn't move, and the two collide.
  1. Only top-level groups sit at fixed positions, pinned to their edge or corner, each a spacing token from it.
  2. Every group with more than one child is auto layout. Texts are children of auto layout, never free layers beside an icon or another text. The only fixed layers inside a group are the plate-behind-a-label case, art that deliberately overlaps a corner, and code-driven layers.
- **Leave text room to grow about 1.5×.** On small screens and phones the game draws small text bigger than Figma shows. A text in hugging auto layout pushes its neighbours; a fixed-width text needs truncation (said on the spec card) or empty space on its growing side.
- **Align to shared lines:** stacked groups share a left edge, items in a row share a centre line, numbers in a column right-align. Almost aligned is made exactly aligned.
- **Every gap is a spacing token,** consistent by kind: every button in a menu column the same gap, every tile in a grid the same gap.
- **Repeated pieces are components,** never a copied and nudged group, which drifts.
- **One menu frame:** every full-screen menu starts from the same frame, so menus line up when a player moves between them: {{FULL: the menu frame's margins, top row and header position on 960 × 540, e.g. Slash on 1920 × 1080: 96 px side margins, Back pinned top-right at y 24, the title at x 96, y 82}}. A screen that needs another frame says so on its spec card.

## Naming

- **PascalCase,** letters and digits only: `AmmoCount`, `PlateFeedRow`. No spaces, slashes or punctuation inside a layer name.
- **Name the role, not the look:** `ReserveAmmo`, not `GrayText`.
- **Unique among siblings;** repeats get numbers: `Row1`, `Row2`.
- **The same element has the same name and path in every state frame and in the phone frame.** States change properties, not names.
- **Design-only layers start with `_`:** `_Backdrop`, `_SafeArea`, `_RobloxControls`, `_Note`, `_Spec`. They are never built.
- **Image layers are named after their asset,** the same name as in the manifest, with a kind prefix:

| Prefix | Kind | Example |
|---|---|---|
| `Icon` | glyphs and icons | `IconLock` |
| `Plate` | 9-slice panels, rows, buttons | `PlateButtonPrimary` |
| `Bg` | backgrounds, vignettes, textures | `BgDeathVignette` |
| `Fx` | flashes, swipes, sprite sheets used in motion | `FxBladeSwipe` |
| `Emblem` | pieces of a layered emblem | `EmblemSkull` |

- **Top-level frames:** `<Screen>/<State>` for states and `<Screen>/Mobile` for the phone frame.
- **Lists** hold instances of one component named `<Thing>1`, `<Thing>2`; the component is the row's design.

## What every screen hands off

On the feature's page, in the preview row, after the pick.

### Every state

One frame per distinct look, listed on the spec card first:

- **Default**
- **Empty:** no data yet
- **Full / max:** the most it ever shows
- **Overflow:** the longest real content, showing how it truncates or wraps
- **Warning / low**
- **Special:** each event look the brief describes
- **Disabled / locked**
- **Selected / active**

Interactive components also get Default, Hover, Pressed, Disabled and, where it applies, Selected. Hover doesn't exist on touch, so nothing essential lives in it. Showing and hiding are motion, not states.

### The phone version

One `<Screen>/Mobile` frame per screen, in its Full / max state. The game builds one responsive layout from the PC frames, so the phone frame shows how that layout adapts; it is never a second layout.

- **Same tree, same names:** only position, size, visibility and text size change. A PC element missing on the phone stays in the tree, hidden. A phone-only element (a touch button) gets a real name and a line on the spec card.
- **Pins carry over:** a group pinned top-right stays pinned top-right.
- **Shrink, lower, cut, rearrange, in that order,** stopping once it fits:
  1. Shrink the PC frame into the safe area, the same groups in the same corners.
  2. Lower the text to the phone's smallest sizes; shorten long copy first.
  3. Cut what doesn't earn its space (descriptions, secondary stats, decoration), hidden in the tree.
  4. Rearrange only what still doesn't fit: stack a row, turn filter buttons into a dropdown, swap a wide button for its icon form, fewer columns.
  5. Fix a touch target under 44 by widening it, never by making it bigger overall.
- **Never make a phone layout bigger to fix crowding.** Phones draw a menu smaller than its frame, and the owner judges size on a real phone.
- **No hover:** everything readable on PC hover is visible or one tap away.
- **One thumb-reachable way out:** Back or close in a top corner.
- **Thumb zones stay clear during play:** about the bottom-left and bottom-right 300 × 200 pt, for the stick and the action buttons.

### Touch controls during play

- **Replace, don't shrink.** On touch, keyboard-only HUD pieces (key hints, a numbered hotbar) hide and touch buttons take their job.
- **Primary actions in an arc around the right thumb:** the most used action largest and nearest the bottom-right corner, rarer ones further in. The left half stays empty for the stick.
- **Sizes in pt, not scaled with the HUD:** primary about 70–80, secondary about 50, nothing under 44.
- **Show a button only when it can be used;** draw its hidden and shown states. A button may change with the move (Slash's Slide becomes Jump while sliding); draw each icon state.
- **Quiet by default:** a glyph over a light plate, so the scene shows through.

### The spec card

A design-only frame `_Spec/<Screen>` beside the state frames:

- **Purpose:** one sentence.
- **States:** each state frame and when it happens.
- **Elements:** every built layer's path; required or optional; the data it shows (`AmmoPanel/Count` = bullets in the magazine); static or code-driven.
- **Interactions:** every button and what the player means by it, with the keyboard and gamepad keys.
- **Phone differences:** what moves, hides or is phone-only.
- **Open questions** for {{OWNER}}.

## Images

Everything Roblox can't draw itself becomes an uploaded PNG.

- **Export as an image:** icons and glyphs, art pieces, chamfered or faceted plates (as 9-slices), backgrounds Roblox can't build (radial gradients, glows, vignettes, noise, textures, blend modes), custom shapes, and frame-by-frame motion art.
- **Never export:** text (it stays live, so it can change, translate and scale), plain rectangles, circles and lines Roblox draws natively, or a whole screen or panel as one picture. When something could go either way, prefer native: it is sharper, lighter and can animate.
- **Canvas:** transparent PNG, sRGB, one asset per frame named exactly the asset name and sized exactly to the export size.
- **Size:** 4× its largest size on the 960 × 540 frame (2× its size on a 1080p screen), rounded up to 64, 128, 256, 512 or 1024. Never over 1024 on a side; Roblox shows nothing bigger.
- **Padding:** at least 2 px of fully transparent pixels round the art, the same across a set. An icon inside a button is uploaded cropped to its art, so the border never shrinks its glyph.
- **Icons on square canvases,** centred, so swapping one never shifts the layout.
- **Layered art shares one canvas,** each piece in its final position, so the pieces line up when stacked.
- **No baked effect Roblox draws natively** (a plain drop shadow).
- **No text, real brands' logos or gore:** Roblox moderates every upload, and a rejected image can't be uploaded again unchanged.
- **White under transparent pixels:** Roblox doesn't premultiply, so black RGB under transparency shows as a dark fringe round a tinted image.

### Tinting

- **Tintable** assets are white and greys only; the game multiplies them by a token. **Full-colour** assets are never tinted. The manifest says which.
- **Pure white becomes exactly the token;** greys become darker versions of it. A tint can only darken: to flash an icon white, the game removes the tint.
- **The tint hits the whole image,** outline included. An outline that must keep its colour is a separate image on the same canvas.
- **Facets go muddy under a tint;** anything recoloured by state is a flat symbol.
- **Preview a tint by multiplying:** a design-only `_Tint` layer in Multiply over the white master, the one place a blend mode is allowed, since it is never built.

### Progress fills

A symbol that fills is exported as layers on one shared canvas: `<Asset>` (the whole symbol, tinted the empty colour), `<Asset>Fill` (the fill alone, no outline, revealed by a hard-edged linear gradient) and, optionally, `<Asset><Piece>Fill` (a piece that lights only at 100%). The reveal runs in one straight direction; the spec card gives where it starts and ends on the canvas (`x 7% → 55%`).

### 9-slice plates

- Designed as a component and exported at its smallest sensible size with the corners intact.
- **The edges and middle survive stretching:** flat colour, or detail that varies only across the stretch.
- **The slice margins** (left, top, right, bottom, in px of the exported image) are drawn on the export frame as `_Slice` and written in the manifest.
- Different corner shapes are different plates.

### Sprite sheets

All frames the same size in a grid, left to right then top to bottom, at most 1024 × 1024, 4–12 frames. The manifest records frame size, count, columns and fps. Longer motion is native motion instead.

### Files and the manifest

- Files go to `assets/UI/<Screen>/<AssetName>.png`, or `assets/UI/Shared/` when several screens use them. Names are unique across the whole game.
- Each screen's manifest, `_Manifest/<Screen>`, is a design-only table beside the asset frames:

| Asset | File | Size | Kind | Tint | 9-slice (L, T, R, B) | Used by | Status | Subject |
|---|---|---|---|---|---|---|---|---|

- **Kind:** icon, plate, background, emblem, fx, sheet. **Status:** `final`, `placeholder` (a stand-in in the right silhouette and size, with the final name) or `needs-art`. **Subject:** for anything not final, one line saying what to draw, never the style.
- Every image layer has a manifest row, and every row is used.

## Motion

Code rebuilds every animation from the Figma keyframes and the timing table, so both are exact, and only what Roblox can animate is animated.

- **A moment is one animation with one trigger:** Show, Hide, State change, Event (reacts and settles back), Value change, Loop (sparingly; loops are noise). Every moment is listed on the spec card.
- **Roblox can animate:** position, scale (non-uniform scale fakes flips and squashes), 2D rotation, opacity (a whole group's too), size (prefer scale for anything holding text, so it doesn't reflow every frame), fill and stroke colour, stroke weight (never on text), corner radius, list spacing and padding, and the drop shadow, sparingly.
- **Roblox can't:** skew, 3D rotation, blur, path trim, morphing shapes, custom masks, blend-mode changes, per-letter motion of normal text. A flip is scale Y 1 → 0 → 1 with the content swapped at 0; a blur-in is a fade and a small scale.
- **Patterns that work:** a wipe is a clipping frame `<Element>Clip` whose width grows while its child stays; a typewriter is opacity only; a count-up shows start and end values; a shine is a light bar moving across a clipped frame; a shake is at most ±8 px for at most 0.25 s; particles at most 12 pieces per moment.
- **Show and hide presets:** {{FULL: the game's named show and hide transitions, written in the timing table instead of keyframed, e.g. Slash: FADE, POP, RISE, SLIDE(x, y), SCALE(from), 0.2 s by default}}.
- **Easings:** only `LINEAR`, `EASE_OUT` (things arriving), `EASE_IN` (things leaving), `EASE_IN_AND_OUT`, the `BACK` variants, `CUSTOM_SPRING` with an explicit bounce, and `HOLD`. Never `GENTLE`, `QUICK`, `BOUNCY`, `SLOW` or a custom bezier: their numbers aren't visible, so code can't match them. Springs suit anything that can retrigger mid-motion.
- **In Figma:** per moment, a storyboard of key poses each labelled with its time (`t = 0.00s`), including the resting pose; an animated frame `Motion/<Screen>/<Moment>` holding an instance of the screen with the keyframes on its inner layers; and rows in the timing table. t = 0 is the trigger. Everything has settled by the last keyframe.
- **The timing table,** `_Timing/<Screen>`, one row per element, property and moment:

| Moment | Trigger | Element path | Property | From → To | Start (s) | Duration (s) | Easing | Retrigger | Notes |
|---|---|---|---|---|---|---|---|---|---|

- **Retrigger:** `Restart`, `Ignore`, `Queue`, `Merge` or `Stack`. Every hold and every limit gets a row too.
- **One loud thing at a time:** when two moments compete, the spec says which waits, merges or moves.
- **Budget:** at most about 20 elements moving at once on a screen and 12 particles; no loops on screens that stay up during play except warning pulses.

## Building it in Roblox

Only when {{OWNER}} asks, one piece at a time: a template the place doesn't have yet, or one part of one (a row, a button, a panel), never every screen at once.

| Tool | Used for |
|---|---|
| Figma MCP (`get_design_context`, `get_metadata`, `get_screenshot`) | measuring the picked component or frame; the reference picture |
| Studio MCP (`claude mcp add Roblox_Studio -s local -- /Applications/RobloxStudio.app/Contents/MacOS/StudioMCP`) | running a build script, `screen_capture`, `upload_image`, `execute_luau` |
| {{FULL: the project's UI build helpers, e.g. Slash: `scripts/ui/studio_mcp.py` (run, capture), `upload.py` (uploads PNGs and keeps their ids), `compare.py` (stacks a Figma frame on a Studio capture and boxes the differences)}} | |

- When several Studio windows are open, every call targets the one whose name has the project's place in it, never the first in the list.
- **Templates live in the place,** under {{FULL: the templates folder, e.g. Slash: `ReplicatedStorage.Interface`}}, and saving the place saves them. Rojo must not map that folder, or it deletes what it doesn't know. Code clones a template and drives it; it never builds a screen's layout.

### Steps

1. **Measure.** Read the picked component or frame from Figma: sizes, positions, auto layout, constraints, radii, strokes, text, bound variables, image layers. Take the numbers from the tool's output, never from a screenshot.
2. **Images.** Export each image layer (Images, above) and upload it; keep each id with the file's hash so an unchanged file is never uploaded twice. New images can take a few minutes to pass moderation before they render.
3. **Write the piece's script,** one per piece, run in Studio's Edit mode: it names the Figma node it builds and the instance it replaces, destroys only the old piece and builds the new one, so Studio edits elsewhere stay. The script is the record of how the piece was made.
4. **Run it,** then check it (below). Fix the script and run it again until it passes.
5. **Save the place.** Commit the script with the code that uses the piece.

### Check

- **Screenshot comparison:** capture Studio at the frame's own size, export the same Figma frame at 1×, stack them and fix the cause of every difference (anchor, size, font, colour, missing image, slice margins). Differences inside code-driven content are expected.
- **Measure what the eye can't judge** (centring, padding, gaps) from `AbsolutePosition` and `AbsoluteSize` through `execute_luau`.
- **Play check:** start Play from Edit mode only, never stopping {{OWNER}}'s session; drive the screen with real data; capture every state the change touches on a desktop size, a small window (1280 × 720) and a phone in the device simulator. Look for overlapping or touching elements, cut-off text, uneven gaps, groups off their shared line, anything in the safe area or under Roblox's controls.

### Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Dark fringe round a tinted plate or outline | black RGB under transparent pixels; Roblox doesn't premultiply | save the master with white RGB under transparency |
| An icon smaller than its slot | the PNG's transparent border | upload it cropped to its art and set the rect on the image (`ImageRectOffset`, `ImageRectSize`) |
| A thin stripe, or an offset a pixel short | Roblox stores `UDim` offsets as integers and truncates | round offsets in the script; anything that glides uses scale or a `UIScale` |
| A hugging frame bigger than in Figma | a child drawn past its box counts toward `AutomaticSize`; Figma ignores it | give the frame a fixed size on that axis |
| Rows taller at 1440p and 4K | an `AutomaticSize.X` text's height is measured unscaled under a `UIScale` above 1 | keep a horizontal row's height fixed at Figma's |
| Text over 100 px drawn too small | Roblox caps `TextSize` at 100 | build it at 100 under a `UIScale` for the rest |
| Text smaller than in Figma | Roblox draws some fonts smaller than Figma does | measure the font's scale once and build every text with it (Slash's Titillium Web: Figma size × 1.515) |
| Elements overlap only in small windows or on phones | the game raised a small text; its neighbour is fixed | hugging list layout or room, never a lower floor |
| A template edit vanished | the place wasn't saved, or Rojo was syncing the templates folder | save the place; Rojo must not map that folder |
| `screen_capture` never answers; the simulator is stuck at window size | the Mac's display slept and Studio stopped rendering | wake the display (`caffeinate -u`) |
| Long MCP results cut off | the Studio MCP truncates results at about 100,000 characters | page the output |
| An image renders blank right after upload | moderation pending | wait a few minutes |

## Before handing off

- [ ] Every state on the spec card has a frame; the phone frame exists and uses the same names.
- [ ] No layer has a default name (`Frame 12`); no built layer starts with a digit or has a space.
- [ ] No unsupported effect is left on a built layer; each was exported or replaced.
- [ ] Every image layer has a manifest row, and every row is used.
- [ ] Every colour, font, timing and gap is bound to a token.
- [ ] HUD states read over both the bright and the dark `_Backdrop`.
- [ ] Every tinted state is master × token; no progress sweeps round a curve; every animated size change is a uniform scale or has its own image.
- [ ] Nothing sits in `_RobloxControls`, the notch margins or the thumb zones; anything beside the controls is marked follows the controls.
- [ ] Only top-level groups are at fixed positions, and every text has room to grow about 1.5×.
- [ ] A menu uses the menu frame, or its spec card says why not.
- [ ] The phone frame was shrunk, lowered, cut, then rearranged; nothing enlarged.
- [ ] Every moment in the brief has a motion entry.
{{END}}
