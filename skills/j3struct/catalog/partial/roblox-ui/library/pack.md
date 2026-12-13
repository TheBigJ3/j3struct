---
factor: roblox-ui
choice: library
picked-when: The Roblox game has screens, menus or a HUD built from templates authored in Studio
requires: [platform/roblox, language/luau, roblox-core/standard]
excludes: []
sources: [Slash src/client/Ui/, tests/ui/, docs/systems/ui-library.md; RobZ the same (brought over from Slash)]
---

A small object-oriented UI library in `src/client/Ui/`: a `UiComponent` base class with props, events, a visibility state machine and a spring; `UiScreen` and `UiManager` for layers, states, groups, keybinds and blocking; keyed lists, dropdowns, scrollbars, fades, scripted tracks, device and breakpoint variants, a fixed-size canvas, and themes. Its own rule is that it knows nothing about the game, so RobZ copied the folder from Slash unchanged, which makes it the strongest cross-game piece both games share. It ships as code: RobZ's copy (newer: `maxScale` on the canvas, `UIShadow` fades, fades passing through non-fading owners, `uiScrollGetMore`), with Slash's newer `UiScreen` (authored text sizes held strongly) and Slash's `UiScreenArea`. Looks stay in templates, so a game restyles its screens there and its tokens through `uiThemeCreate`; `UiTheme.DEFAULT_THEME` is a neutral dark default, not either game's palette.

## Adds

- `src/client/Ui/*.luau`: the library, `--!strict`, requiring only `Ui/`, `src/shared/Core/` and Roblox services.
- `src/client/Ui/AGENT.md`: nothing game-specific in the folder, classes inherit `UiComponent`, visibility only through the state machine and the manager, the library never reads devices, everything a component creates is released by `uiDestroy`, fades and variants restyle through their bases, the pure modules stay pure.
- `tests/ui/*.test.luau`: Lune tests of the pure rules (canvas, component settle order, devices, keyed diffs, layers, popups, hide reasons, scroll, tracks, variants).
- `Docs/systems/ui-library.md`: how components, screens, the manager, devices, the canvas, variants, themes, scrollbars and dropdowns behave.

## Full-dynamic slots

- `Docs/systems/ui-library.md` → `{{FULL: the doc for this game's screens}}`: where the game's input adapter, theme and screens are described (`Docs/systems/interface.md` once it exists).

## Choices not taken

- The game's screens, its `InterfaceController` and the input adapter (`src/client/Interface/`): every screen is game content. The library starts from the game's controller (`UiManager.uiCreateManager`), so it adds no line to `Main.client.luau`.
- Either game's theme tokens, fonts and Figma variable snapshot: a game's look, kept in its templates and its `uiThemeCreate` overrides.
- Slash's and RobZ's interface tests (`drag`, `hud`, `interface*`, `inventory`, `proximity`, `tooltip`, `*View`): they test game screens, not the library.
- The UI designer's Figma flow and screen briefs (Slash `docs/ui/`, RobZ `docs/ui-design/`): a separate design pack.
- Gamepad selection navigation and row pooling in `UiList`: neither game built them ("Not built" in the doc).
