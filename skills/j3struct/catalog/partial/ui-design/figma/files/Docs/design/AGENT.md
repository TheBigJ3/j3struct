# Docs/design: designing in Figma

Every screen, component, state or look for {{PROJECT}}'s {{IF platform/web-monorepo}}apps{{END}}{{IF platform/roblox}}game{{END}} is designed in Figma first: a board of versions to choose from, then components from the pick. This file governs `Docs/design/`{{IF images/chatgpt}}, the UI's images{{END}} and every {{PROJECT}} Figma file.

## Before any Figma work, read

In this order, each one whole, never from a summary:

1. `Docs/design/organization.md`: the Figma files, their pages, and where every component lives.
{{IF platform/web-monorepo}}2. The app's `AGENT.md` (`apps/<app>/AGENT.md`), for who uses it and its Look rules.
3. The "Components" section of `apps/ProgrammingStyle.md`, because Figma components map one to one onto code components.
{{END}}{{IF platform/roblox}}2. `Docs/design/roblox.md`: what Roblox can draw, screens and safe areas, layout, naming, what every screen hands off, images, motion, and building it in Roblox.
3. {{FULL: the file that holds the game's Look rules, e.g. the client UI folder's `AGENT.md` → Look (RobZ kept it in `docs/ui-design/style.md`: Noir Stitched, charcoal trays, a dashed stitch inside every surface, gold for primary and selected)}}.
{{END}}4. The decision doc of the feature being designed (`Docs/initial/`, `Docs/decisions/`, `Docs/systems/`), so a design fits what the system does and doesn't invent product concepts.
{{IF images/chatgpt}}5. The root `CLAUDE.md` → Generating images in ChatGPT, before making or changing an image.
{{END}}
## Scope

- **Figma and this folder only.** Never change {{IF platform/web-monorepo}}`apps/` or `packages/`{{END}}{{IF platform/roblox}}Roblox (the templates in the place, `src/`){{END}} from a design unless {{OWNER}} asks for it in that request; an earlier "build it" doesn't carry over. Once a design is done, offer the code side as a question.
{{IF platform/roblox}}- **No Figma → Roblox generator** (the owner's decision): a generator made misaligned, broken UI and a pipeline nobody could follow. Roblox UI is built by hand from the picked design, one piece at a time, only when {{OWNER}} asks (`Docs/design/roblox.md` → Building it in Roblox).
{{END}}- **Write through the Figma MCP's `use_figma`**, after loading the `figma-use` skill. Check every change with `get_screenshot`. The `figma-desktop` MCP is read-only.
{{IF company}}- **Brand mocks as {{PROJECT}}**, never {{COMPANY}} (the parent company).
{{END}}{{IF external/not-owned-yet}}- Domains and names shown in a mock are placeholders.
{{END}}
## When a design starts as three versions

- **A variations board is for big work** that may shift things around (a new layout, a new way to navigate, a pattern many screens will use) and for anything where the best look isn't clear (the owner's rule). Everything else, like a new piece or state on a screen already designed, goes straight to components, marked Claude's pick, not confirmed. Components asked for outright skip the board too.
- **Design for the person using it for the first time:** they should find their way without help (the owner's rule).
- **At least three versions** (A, B, C) that differ in approach (where it sits, what it is, how it works), not only in colour or size.
{{IF platform/web-monorepo}}- **Start from Mobbin, before drawing anything** (the owner's rule: boards drawn without references came back as looking really bad). Build each version on two or three Mobbin screens and place them on the board under it. Where a version shows a photo, use a real one, never a gradient stand-in.
{{END}}{{IF platform/roblox}}- **Start from references, before drawing anything:** the game UI named in the screen's brief, with what to take from each. Place them on the board under the version built on them.
{{END}}- **Plain frames only:** no new components or variables on a board. Instances of components that already exist are fine. A colour with no variable yet stays a raw value until the pick.
- **The board:**
  - a frame `<Feature> — variations` on the feature's page, in clear space right of `Components`
  - a title, then one paragraph: what it is for, which texts and numbers are examples, and what is still undecided
  - one section per version, two to a row:
    - the label `A — <name>`
    - a screen mock in the frame size (`organization.md` → Frames), a clone of the page's preview, showing the version in the situation that needs it (an empty list, a refusal, the longest real content)
    - a close-up at 1.5 or 2× on a light backdrop
    - notes: what it is (•), what's good (+), what's bad (−), and how it moves
{{IF platform/web-monorepo}}- **Show each width where the layout differs:** desktop and phone, as `organization.md` → Frames lists per app. On phone: no hover, thumb reach, the on-screen keyboard.
{{END}}{{IF platform/roblox}}- **Show each device where the layout differs:**
  - PC: keyboard keys and mouse
  - Xbox: gamepad prompts and the focus ring
  - mobile: Roblox's thumbstick and jump button, no hover or right click, the reach of the thumbs, drawn small (`Docs/design/roblox.md` → The phone version)
{{END}}{{IF images/chatgpt}}- **Images and icons get options too:** a ChatGPT sheet of three takes, cut into the board.
{{END}}- **Before showing it,** screenshot the board and fix every overlap, clipped or spilling text, and misalignment.
- **The reply:** the board's link, one line per version, a recommendation and why, and what is still undecided. Then wait for the pick.

## Once a design is locked in, in the same change

- A design is locked in when {{OWNER}} picks it, whole or mixed ("A, with B's header"). From then on it exists only as components: the board, the versions not picked and every reference image are deleted.
- **Components:** the picked version, on its feature's page, in a labelled group inside `Components`. Anything used in many components goes on `General` instead, with all its variants (`organization.md` → Where a component goes).
{{IF platform/web-monorepo}}  - named exactly as the code component will be, so the Figma component and `components/system/<system>/<Name>/` match
{{END}}{{IF platform/roblox}}  - named exactly as the Roblox template will be (`Docs/design/roblox.md` → Naming)
{{END}}  - every colour bound to a variable
  - a property for whatever an instance changes (text, booleans, instance swaps); variants for {{IF platform/web-monorepo}}what the code takes as a prop{{END}}{{IF platform/roblox}}its states (Default, Hover, Pressed, Disabled, and Selected where it applies){{END}}
  - variants that differ in content own that content, because a shared property's default shows on every variant
  - a description naming the pick, what it was picked over, the date, and {{OWNER}}'s words when they set a rule
- **A preview,** `Preview / <Feature> <state>`, from the picked mock, rebuilt with instances, at the end of the page's preview row.
{{IF platform/roblox}}- **The hand-off frames** beside the previews: every state, the phone frame and the spec card (`Docs/design/roblox.md` → What every screen hands off).
{{END}}- **Clean up:** delete the board, the other versions and the references.
- **Docs:** the component's row in `organization.md` → Where components live, and any new rule other screens must follow in the Look.
- **Check it:** screenshot the component set and the preview, and measure what the eye can't judge (centring, padding, sizes).
- **Report:**
  - the links and what was built
  - what is {{OWNER}}'s pick and what are Claude's picks, not confirmed
  - what is not designed or not decided
  - that no {{IF platform/web-monorepo}}app code{{END}}{{IF platform/roblox}}Roblox template or code{{END}} was touched

## Design rules

- **The look is the Look's:** {{IF platform/web-monorepo}}the app's `AGENT.md` → Look{{END}}{{IF platform/roblox}}the file named in "Before any Figma work" above{{END}}. Nothing is invented per screen.
- **Bind everything to the foundations** (`organization.md` → Foundations): every colour to the colour collection, every padding and gap to `Spacing`, every corner to `Radius`, every icon size to `Size`, every text to a text style. Change a value in its variable or style, never on a component, so every component follows. A value that isn't on a scale is first added to it.
- **Colours:** every colour has a value per mode the file has, each an alias of `Primitives`; components never point at a primitive.{{IF platform/web-monorepo}} Variables are named after the `@theme` token they become in the app's `index.css`, and their code syntax says it.{{END}}
- **State colours by mode:** a selected or active variant sets the `State` collection's mode to `Active`, so its icons and labels change colour without overrides.
- **Type:** the {{IF platform/web-monorepo}}app's{{END}}{{IF platform/roblox}}game's{{END}} fonts in designs, through the text styles{{IF platform/roblox}}, and only fonts Roblox has{{END}}; Inter only for a board's labels and notes.
- **Reuse first:** before designing a piece, look for one that does the job in the Figma file and in the code's shared components ({{FULL: where shared UI components live in code, e.g. TicketBase: `@ticketbase/app-ui` and the app's `components/template/`; RobZ: `src/client/Interface`}}). Never make a second version of an existing piece.
- **Real context:** {{FULL: what every mock carries so it reads like the real screen, e.g. TicketBase: the organization, the project and, in the sandbox, the `SandboxBanner`; RobZ: the game-screen backdrop with the HUD}}. Money, names and counts in a mock are examples, marked as examples.
- **Every UI moves:** say how it enters, leaves and reacts (press, refusal, change) in the notes and in the component's description; {{IF platform/web-monorepo}}the code builds it with `motion`{{END}}{{IF platform/roblox}}specified as `Docs/design/roblox.md` → Motion says{{END}}.
- **Touch:** targets at least 44 {{IF platform/web-monorepo}}px{{END}}{{IF platform/roblox}}design px, and nothing under Roblox's own buttons (the top-left controls, the thumbstick, jump){{END}}.
{{IF platform/roblox}}- **No explainer copy:** names, prices and buttons; no fine print or how-to lines.
{{END}}
## Icons

- **One set:** {{FULL: the icon family and where new icons come from, e.g. TicketBase: Google Material Symbols Outlined (weight 400, grade 0, fill 0), downloaded as SVG from fonts.google.com/icons, never drawn by hand; RobZ: filled grey glyphs, 24 × 24, filled with their details cut out or one even stroke of 3 with round caps and joins, never colourful item-style art}}.
- Each icon is a component named `Icon / <name>`, coloured by the content variable, with constraints Scale.
- **The same padding on every icon** (the owner's rule):
  - a square box, with the drawing centred on both axes
  - padding on the drawing's long side: {{FULL: the fraction of the box, e.g. RobZ: 1/12, so 2 of a 24 glyph and 4 of a 48 item icon}}
  - the short side is centred, and opposite sides match within 0.5 px
  - measured on what is drawn, strokes included
  - a shape that can be drawn square is, so all four sides match
{{IF platform/roblox}}- Every icon reaches Roblox as a PNG (`Docs/design/roblox.md` → Images).
{{END}}{{IF images/chatgpt}}- **Icon images from ChatGPT:**
  - ask for one flat colour, filled, no outline in another colour, no shading
  - from the image, keep only its alpha, with faint noise thresholded out
  - recolour every pixel to the variable's exact value
  - cut the drawing's measured box and pad it to the rule
  - resize with Lanczos
  - keep the sheet and the prompt beside the exported icon
{{END}}
## Writing it down

- **Decisions are {{OWNER}}'s.** Write a pick as `{{OWNER}}'s pick, "B"`, with what it was picked over, and quote {{OWNER}}'s request, with its date, when it sets a rule. Anything Claude chose is "Claude's pick, not confirmed".
- **Mark the gaps:** `Not designed:` and `Not decided:` lines; example texts and numbers are marked as examples.
- A component's look lives in Figma, not in a doc (root `AGENT.md` → Docs). This folder holds only how the work is done and where things are. One fact lives in one place.

## Figma pitfalls

- **A failed `use_figma` script changes nothing.** Check the canvas, fix the script, and run it whole again.
- **An auto-layout preview places every child in its flow.** Anything floated over it needs `layoutPositioning = 'ABSOLUTE'`, or it lands under the last child.
- **Resizing a frame moves its children by their constraints.** Resize first, then place the children.
- **`resize()` after hug sizing makes it fixed.** Set `AUTO` again after resizing, or a card won't grow with its text.
- **Switch pages once per script.** Work on several pages runs as parallel calls. `getNodeByIdAsync` still reaches a component on another page, to make instances of it.
- **An instance can't override the size or position of a nested layer,** only padding and properties, so anything that varies per use is built on padding or a property. A resize of a layer inside an instance does nothing and reports no error: to show a code-driven width (a bar's fill), hide the instance's fill and draw a design-only `_FillPreview` at the example width.
- **Measure, never eyeball.** Figma places a vector's path from its own corner, so a fresh vector sits in its box's top-left wherever its path's numbers put it. Centre it by `absoluteRenderBounds` and check the gaps in numbers.
- **An icon's glyph frame scales (constraints `SCALE`).** With `MIN`, an instance sized smaller keeps the full-size glyph, which spills out of its box.
- **`description` reads back HTML-escaped and escapes again on write.** Unescape what you read before writing it back, or every quote gains a layer of `&amp;`.
- **The file's own name can't be changed from `use_figma`.** Rename the file by hand in Figma.
- **A colour variable bound to a paint loses transparency.** A variable whose value has alpha, a bound paint with its own opacity, and a gradient stop bound to a variable all render solid (or black inside instances). Store a tint as a solid colour variable, put opacity on a layer of its own, and keep a fading gradient's colours raw.
- **A change to the height of something every preview shares** (a top bar, a banner) moves everything in a preview's flow, but not what floats over it: overlays (toasts, open menus, side sheets) and prototype hotspots stay behind. In the same script: record which layer each hotspot sits on and its offset, make the change, put each hotspot back on its layer, and move the overlays by the same amount.
- **A screenshot of a fresh clone can leave image fills black.** Screenshot the real frame before deciding an image is lost.
- **`get_screenshot` can show an old render.** When it disagrees with the layer data, check with `node.screenshot()` inside `use_figma`, which renders the file as it is.
- **`use_figma` can only write text in fonts it can load** (`listAvailableFontsAsync()`). Set new text in a stand-in font, say so on the board, and swap it by hand.
- **`export_video` renders only about the first 2 seconds of a timeline.** To check a later moment, duplicate the animated frame with its keyframes shifted earlier, check it, and delete the duplicate.

## Changing these rules

- A rule learned the hard way goes into the file that owns it, as the rule with its reason in one line: working rules and pitfalls here, where things live in `organization.md`{{IF platform/roblox}}, what Roblox can draw and how it is built in `roblox.md`{{END}}.
