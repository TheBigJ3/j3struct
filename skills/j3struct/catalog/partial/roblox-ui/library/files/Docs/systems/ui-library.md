# UI library

A small object-oriented UI library in `src/client/Ui`, on top of `src/shared/Core` (`Signal`, `Value`, `Spring`, `StateMachine`, `Destructor`). It knows nothing about this game: the game supplies templates, data, input and the active device. Looks are authored in templates; code clones a template and drives it. This game's input adapter, theme and screens live in `src/client/Interface/`: {{FULL: the doc for this game's screens, e.g. `Docs/systems/interface.md`, or "Not built: the game's screens"}}.

## Pieces

| Module | Role |
|---|---|
| `UiComponent` | Base class: owns a GUI instance (cloned template or adopted slot), props, child components, events, a visibility state machine and spring, a transition and a `Destructor` |
| `UiScreen` | Subclass for a top-level `ScreenGui`: layer, groups, hides, keybinds, blocking, `closed` signal, canvas |
| `UiManager` | Owns every screen: layers, open / close / back, states, groups with hide reasons, keybind dispatch, blocking, one render step |
| `UiList` | Subclass rendering an array as keyed rows, reusing rows by key |
| `UiDropdown` | Subclass driving a dropdown the template draws |
| `UiScrollbar` | Component driving a scrollbar the template draws |
| `UiTransition` | Show / hide presets `NONE`, `FADE`, `POP`, `RISE`; builders for slide, scale and combinations |
| `UiFade` | Fades a GUI subtree from its authored transparencies, `ViewportFrame` content included |
| `UiTrack` | Scripted tweens without TweenService: timed segments sampled at any time, plus `Cues` |
| `UiTheme` | Colour, font and time tokens (`times`: `fast`, `normal`, `slow`; values in `UiTheme.DEFAULT_THEME`) |
| `UiVariants` | Applies `<Variant>_<Property>` attributes for the active device, breakpoint and local states |
| `UiScreenArea` | The whole screen as GuiObjects see it (`uiScreenAreaGet` → top-left, size), a phone's notch and home-bar strips included, measured by an empty `ScreenGui` with `ScreenInsets = None`. `Camera.ViewportSize` leaves those strips out: anything that must reach the glass's edge (a background, a dim) measures this |
| `UiCanvas`, `UiDevices`, `UiLayers`, `UiReasons`, `UiKeyed`, `UiScroll`, `UiPopup` | Pure rules (canvas scale and fits, device lookup, layer modes, hide reasons, keyed diffs, scroll thumb, popup placement) |

## Rules

- Nothing in `src/client/Ui` knows about this game (`src/client/Ui/AGENT.md`). Input, data and the device come in through `UiManager` options or props.
- A component is a class inheriting from `UiComponent` with static configuration (`name`, `template`, `transition`, `showTime` / `hideTime`, `startShown`, `emits`, `presets`; screens add `layer`, `displayOrder`, `groups`, `hides`, `keybinds`, `blocking`, `canvas`) and `uiOn*` hook overrides. `template = nil` adopts the slot it is mounted on.
- Defaults: transition `NONE` for components and `FADE` for screens; show / hide time `normal`; children start shown, screens hidden.
- Hooks: `uiOnCreate`, `uiOnUpdate`, `uiOnShow` / `uiOnHide` (a transition starts), `uiOnHidden` (fully hidden; also runs on every mounted child that was still showing, parents first, so each settles its own motion), `uiOnStep(dt, alpha)` (every frame while not hidden), `uiOnDevice`, `uiOnBreakpoint`, `uiOnFit`, `uiOnDestroy`.
- Every connection and instance a component creates goes through `uiAdd`, `uiConnect`, `uiObserve`, `uiBindProp`, `uiConnectProp` or `uiMount`, so `uiDestroy` releases it.
- Nothing sets `Visible` on a component's root by hand; visibility is `uiShow` / `uiHide` / `uiSetShown`, and screens are shown only by the manager.
- All screens step from one render binding after the camera. `uiOnStep` must not yield or create instances.

```lua
local CounterComponent = setmetatable({}, { __index = UiComponent })
CounterComponent.__index = CounterComponent
CounterComponent.name = "Counter"
CounterComponent.template = "Counter"

function CounterComponent.uiOnCreate(self, props)
	local label = self:uiFind("Count") :: TextLabel
	self:uiBindProp("count", function(count)
		label.Text = tostring(count)
	end)
end
```

## Props and events

- Props are the one way data goes in. A prop is a plain value, a `Value` (live), a `Signal` or a getter function read every frame. The same screen works with `{ count = 30 }` or `{ count = countValue }`.
- `uiBindProp(key, fn)` runs now and on every change, following a `Value` and rebinding if the prop is replaced. `uiConnectProp` does the same for a `Signal`. `uiRead(key)` unwraps for per-frame reads.
- `uiSetProps(partial)` merges, rebinds what changed, then calls `uiOnUpdate`. It cannot set a prop to `nil`; use `false` or a sentinel.
- Events: a component declares `emits` and calls `uiEmit(name, ...)`. The owner listens with `manager:uiOn(screen, name, fn)`. Components never call gameplay code.
- `uiFind(path)` errors naming a missing path; `uiFindOptional` / `uiMountOptional` skip.

## Composition, visibility and transitions

- `uiMount(Class, slot, props)` creates a child: a template is cloned into the slot, or the child adopts the slot itself, so a screen's template splits into reusable pieces. Children step after their parent, fade with it and are destroyed with it.
- Each component has a `Hidden → Showing → Shown → Hiding` machine and a spring. `alpha` is the spring times the parent's alpha.
- `FADE` scales every transparency in the subtree from its authored value: `1 − (1 − base) × alpha`, outlines (`UIStroke`) and drop shadows (`UIShadow`) included; a shadow left out stays solid after its element has faded. A `CanvasGroup` root fades with one `GroupTransparency` write. Children that fade themselves are skipped, so nested fades multiply. A child of an owner that doesn't fade (a row in a `UiList`) is skipped by every owner up to the nearest one that fades.
- Slide and scale transitions use the unclamped spring, so damping below 1 overshoots (`POP` = fade + an underdamped scale-up; `RISE` = fade + a short upward slide; both defined at the bottom of `src/client/Ui/UiTransition.luau`).
- Scripted motion beyond show / hide uses `NONE`, its own fades from `uiCreateFade(root, stop?, skip?)` and `UiTrack` tracks:
  - `stop(instance)` leaves that subtree alone; `skip(instance, property)` leaves one property alone.
  - Write segments when the moment happens (`uiTrackTo`; without `from` it continues from the current value, so interruptions don't jump), sample in `uiOnStep` (`uiTrackSample`), freeze with `uiTrackCut`, snap with `uiTrackSet`. One-off changes go in `Cues`.
- Fades capture authored transparencies the first time they see an element. Code that changes a faded element's transparency for good calls `uiFadeSetBase`, or the next fade writes the old value back.

## Manager and screens

```lua
local ui = UiManager.uiCreateManager({
	parent = playerGui,
	templates = ReplicatedStorage.Interface,
	input = adapter,
	device = deviceValue,
	theme = UiTheme.uiThemeCreate({ colors = { accent = Color3.new(1, 0, 0) } }),
})
ui:uiRegister(ShopScreen, { currency = currencyValue })
ui:uiStart()
ui:uiOpen("Shop", props, onClosed)
```

Screens are created once at `uiRegister` and reused; opening only changes props and visibility.

### Layers

Default layers (`src/client/Ui/UiLayers.luau`), bottom to top:

| Layer | Mode | Blocking |
|---|---|---|
| `Hud` | `Free`: any number open | no |
| `Menu` | `Stack`: only the top shows; closing it shows the one below | yes |
| `Modal` | `Overlay`: all show, newest on top and focused | yes |
| `Toast` | `Free` | no |

`Single` (one open, no history) also exists; layers are configurable (`options.layers`). `DisplayOrder` = layer order + the screen's `displayOrder` (+ its position in an Overlay).

### States, groups and hide reasons

- `uiDefineState(name, screens)` then `uiSetState(name)`: closes every open screen not listed, in every layer, and opens the listed ones.
- A screen's `groups` (plus its own name) put it in groups. `uiHideGroup(group, reason)` hides them until `uiShowGroup(group, reason)`. Reasons are counted, so independent systems never undo each other. Open state is kept while hidden.
- `hides = { "Hud" }` hides those groups while the screen is displayed, never itself.

### Keybinds and blocking

The manager reaches input only through an adapter: `{ bind = function(action, fn) -> disconnect, setBlocking = function(blocking) }`.

- `keybinds = { Back = "uiClose", Confirm = function(screen) end }`: an action goes to one screen only, the highest layer with focus (top of a Stack / Single / Overlay, any open Free screen), never to one under a blocking layer.
- `uiBindToggle(action, screen)`: opens and closes a screen when no focused screen handles the action.
- `setBlocking` is called while any blocking screen shows, so the game can switch gameplay input off and free the cursor.

### Lists

`self:uiMount(UiList, "Feed", { row = RowComponent, items = itemsValue, key = fn })`. Rows get `item`, `index`, `key` and `rowProps`. A changed `items` keeps rows whose key survives (`uiOnUpdate`), builds new rows hidden then shows them, removes missing rows with `uiRemove` (transition out, then destroy) and sets `LayoutOrder`. Duplicate keys are an error. Default key: `item.key`, `item.id`, the plain value, then the index.

## Devices

The game passes `device`, a `Value<string>`; without it every element shows. Use the smallest level that fits:

1. **Elements.** A `UiDevices` attribute (`"Gamepad"`, `"KeyboardMouse, Touch"`) shows an element only on those devices. It sets `Visible`, so code never also toggles that element. Ignored on a component root.
2. **Code.** Per-device values go in `presets = { Default = {...}, Gamepad = {...} }`, read with `uiGetPreset` / `uiBindPreset`. A key in neither table is an error, so a typo fails loudly; use `false`, not `nil`, for off. A child that needs its screen's value gets it as a prop. `uiOnDevice` covers what a table can't.
3. **Templates.** A string template is looked up as `<device>.<template>` first. When the device changes, a screen whose template (or a child's) now resolves differently is rebuilt from the new template with its props, the same `events` and `closed` signals and its shown state, without a transition. A device template keeps the shared template's contract; anything that must survive a rebuild lives in props.

## Canvas and breakpoints

A screen designed at a fixed size declares `canvas = { size, minWidth, compact = { below, height, minWidth }?, minTextSize?, maxScale? }`. The template needs a `Canvas` frame directly under its `ScreenGui` with everything inside in design px.

- Scale from the `ScreenGui`'s `AbsoluteSize` (its inset area): Regular `min(height / size.Y, width / minWidth)`; Compact (only below `compact.below` px of height) `min(height / compact.height, width / compact.minWidth)`.
- Set `maxScale` to cap the result in either breakpoint.
- The screen sets `UIScale.Scale = scale` and `Canvas.Size = 1 / scale`, so edge-pinned elements keep their margins × scale and extra width becomes space between groups. `screen.canvasScale` holds it.
- A breakpoint change re-applies every component's variants, then calls `uiOnBreakpoint`; `uiGetBreakpoint()` reads it.
- Everything below re-runs after every resize, device change and change of Roblox's controls; `screen:uiUpdateCanvas()` runs it by hand. Fits run before pushes.

### Minimum text size

- Every text under `Canvas` is raised until `TextSize × scale ≥ minTextSize` and gets its size back when the scale grows. The scale counts every `UiFit` ancestor's fit scale.
- The wanted size is the variant-resolved `TextSize`. Code that changes a `TextSize` for good uses `uiSetBase`.
- A raised text grows around its `TextYAlignment`, so a caption pinned near an edge is bottom- or top-aligned in its template.
- `UiMinTextScale` holds a text to that share of the minimum (secondary labels).
- `UiRaiseGrow` grows the text's box with the raise (a `Size` adjust); in a bottom-stacked list it pushes what is above.
- A text with no variant keeps its authored size in the screen's `canvasTextSizes`, a strong table emptied as texts leave the canvas. Pitfall: a weak-keyed table loses a live Instance's entry on a garbage collection, so a size raised for a small start-up viewport is taken as the authored one and the text stays big at every later scale.
- Pitfall: Roblox keeps the old box of an auto-sized text when `TextSize` changes in the same frame as an ancestor `UIScale`. The raise re-sets `AutomaticSize` on the next resume.

### Space-aware attributes

On any `GuiObject` under `Canvas`:

- **`UiFit = "Right"`**: one uniform `UIScale` so that, with its `Position` point fixed, the right edge reaches the canvas's right edge minus the X margin and the bottom stays above the canvas bottom minus the Y margin. Scale = `min((canvasW − marginX − pivotX) / ((1 − anchorX) × w), (canvasH − marginY − pivotY) / ((1 − anchorY) × h))`, at least `MIN_FIT` (`src/client/Ui/UiCanvas.luau`), rounded down to four decimals so an edge never passes its margin, capped by `UiFitMax` (1 = shrink only). `w × h` is the authored size; child scales (hover) multiply on top.
- **`UiFit = "Down"`**: the height changes (a `Size` adjust, no scale) so the bottom reaches the canvas bottom minus the Y margin, never below 0. Children pinned to stretch or to the bottom follow. It is measured at rest: an element's own `UIScale` (a pop) must be 1 when the canvas updates.
- **Margins:** `UiFitMargin` (design px, default `FIT_MARGIN` in `src/client/Ui/UiScreen.luau`) for right and bottom; `UiFitMarginX` / `UiFitMarginY` override one side.
- **Reflow:** before the scale is computed, the innermost component holding the fitted element gets `uiOnFit(room, element)` (room in design px from the element's `Position` point to the margins). It may change its layout (more grid columns) and return the new size at scale 1, or nil to have it measured. When the fit turns off it gets `uiOnFit(nil, element)`; a component fitting different parts per breakpoint compares `element`.
- **`UiAvoidControls = true`**, gap `UiAvoidControlsGap` (design px, default `AVOID_GAP` in `src/client/Ui/UiScreen.luau`): if the element overlaps Roblox's controls horizontally, it is pushed down in whole design px until its top is at least the controls' bottom + gap × scale. The controls keep their real pixel size while the canvas scales, so an element that clears them at 1080p can slide under them in a small window.
  - The controls span x from 0 to `GuiService.TopbarInset.Min.X` and y from 0 to `TopbarInset.Max.Y`. An empty inset (before they exist, or hidden on gamepad) means no push.
  - Elements under a pushed one follow it with a larger gap (the pushed element's gap + the distance between their tops), so a column moves together.
  - `UiAvoidControlsShrink = true` gives the push back from the height, so the bottom stays put.
  - `UiAvoidControlsSpan = true` pushes whenever the controls row reaches its top, wherever it sits horizontally.

### Adjusts

- Fits, pushes and code offsets write through the variants' adjust: `self:uiSetAdjust(instance, property, adjust?, key?)` (`UiVariants.uiVariantsSetAdjust`), a function applied on top of the base → device → breakpoint value and kept across later variant changes and `uiSetBase`. `nil` removes it.
- Each owner holds its own key (the canvas uses the attribute names; code without a key uses `""`); all adjusts of a property apply in key order, so a screen's slide stacks on the canvas push of the same panel. Setting a key again replaces only that owner's adjust.
- `uiVariantsGetBase` never includes adjusts; `uiVariantsGetResolved` is the value base → device → breakpoint → local states resolve to, without adjusts (what a component measures its layout from).
- A slide captures the adjusted `Position` as its rest value. Code that moves a `UiAvoidControls` element for good uses `uiSetBase`.

## Variants

Template elements carry `<Variant>_<Property>` attributes (`Compact_Position`, `Gamepad_TextSize`, `Compact_FillDirection` on a `UIListLayout`, `Compact_PaddingTop` on a `UIPadding`). Each component that owns its GUI records each named property's authored value as its base and applies the active variants: device, then breakpoint, then local states; later wins, and a variant turning off restores the base. Values are typed attributes; a string is accepted for an `EnumItem` (its name) and for `FontFace` (a `FontWeight` name).

- **`Visible` only hides.** The result is the base and no active variant saying `false`. A compact-only element is authored visible with `Regular_Visible = false`.
- Code writing `Visible` sets the new base. Roblox fires no change when code writes the value a variant already shows, so code hiding an element with `*_Visible` attributes calls `uiSetVisible(instance, false)`.
- **Any other property** with variant attributes is rewritten on every device or breakpoint change. Code that changes it for good calls `uiSetBase`. Motion that offsets it captures its rest value at the start and again in `uiOnBreakpoint` / `uiOnDevice`, or uses an adjust.
- **Local states:** `uiSetVariantStates(instance, { "Hover", "Selected" })` activates those names on that subtree only, after device and breakpoint; `{}` turns them off. Buttons use it for `Hover` / `Pressed` / `Selected` / `Disabled`.
- **Fades:** a variant writing a transparency updates the base of every `uiCreateFade` fade in the screen's component tree that tracks it (ancestors included) and writes the faded value at once, so a state shown during a fade (a hover outline) fades with its module. Fades made with `UiFade.uiFadeCreate` directly don't get this.
- **Library attributes:** a property named `Ui…` is that attribute, so `Compact_UiFit = ""` or `Gamepad_UiFitMargin = 48` switch canvas attributes per variant.
- `UiVariants.uiVariantsCreate(root, names?)` limits an instance to some variant names.

## Themes

`UiTheme.DEFAULT_THEME` holds `colors`, `fonts`, `times`; `uiThemeCreate(overrides)` merges. `UiColor` (text / image / stroke / background by class), `UiBackground` and `UiFont` attributes name tokens and are applied when a template is cloned, before variants record their bases. Components read `self.theme` for anything else.

## Scrollbars

`UiScrollbar` adopts a template root with `Track` and `Track.Thumb`. Mount it with `{ target = <ScrollingFrame> }` and `startShown = false`; it shows itself only while the target overflows.

- The thumb is the visible share of the canvas (at least `UiScrollbarMinThumb` of the track, default `MIN_THUMB` in `src/client/Ui/UiScrollbar.luau`), in track-relative scale, so canvas scale and device never enter the maths (`UiScroll`).
- Dragging the thumb scrolls through a `UIDragDetector` with `CustomOffset` (the detector reports, the component positions). A press on the track beside the thumb pages by `UiScroll.PAGE` of the window.
- Local states `Hover` and `Pressed` on the thumb; the template gives them colours.
- It re-renders on the target's `CanvasPosition`, `AbsoluteCanvasSize`, `AbsoluteWindowSize` and the track's size, never per frame. Set the target's `ScrollBarThickness = 0`; wheel and touch scrolling stay the `ScrollingFrame`'s.
- `UiScroll.uiScrollGetMore` says whether more of the canvas lies past the window's start and its end, for edge cues (a game's scroll fades).

## Dropdowns

`UiDropdown` adopts a template root (a plain frame, no layout object). The look is entirely the template's, so a dropdown is restyled in its template, not code.

- Contract: `Button` (a `GuiButton`; a `Label` under it shows the choice) and `List` (authored hidden). Under `List`, one row named `Option` (or the lowest `Option<N>`; other drawn rows are removed) is copied per option into the frame it was drawn in. Attributes `UiDropdownGap` (default `GAP` in `src/client/Ui/UiDropdown.luau`) and `UiDropdownAlign` (`"Left"` or `"Right"`).
- Props `options` (`{ value, label }`, or a `Value` of them), `selected`, optional `optionClass`. Emits `Select(value)` and `Toggle(open)`.
- Rows are a `UiList` keyed by `value`. The chosen row has local state `Selected` on `uiDropdownOptionGetLook()` (a subclass returns a child such as `Visual` so a button component's states don't collide).
- While open: the root gets local state `Open` and a raised `ZIndex` (so the root should sit beside what the list must cover); a transparent full-screen `Blocker` closes on a press elsewhere without reaching what is under it; an `Active` `ListBlocker` sinks presses on the list's plate or between rows. The list's `ZIndex` stays 3 or more so both fit beneath it.
- Placement (`UiPopup.uiPopupPlace`): below the button, above when only that side has room, slid inside the `ScreenGui`; re-placed every frame while open as a `Position` adjust.
- Closes on a pick, the `Blocker`, the `Button`, `uiDropdownClose()` (the owner calls it from its back key first) and hiding. Gamepad: opening selects the chosen row; closing returns the selection to `Button`.

## Testing

`./scripts/test.sh` runs `tests/ui/` (`uiCanvas`, `uiComponent`, `uiDevices`, `uiKeyed`, `uiLayers`, `uiPopup`, `uiReasons`, `uiScroll`, `uiTrack`, `uiVariants`). Instance behaviour is checked through the game's screens in a play-test of a local copy (root `AGENT.md` → "Seeing and testing in Studio").

## Not built

Gamepad selection navigation in the library (each screen manages `GuiService.SelectedObject`); row pooling in `UiList`.
