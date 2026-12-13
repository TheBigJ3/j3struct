# Design and art

[Back to README](../README.md)

| Factor | Choices | What you get |
|---|---|---|
| `ui-design` | `figma` | UI designed in Figma before it's built |
| `models` | `blender-modeler` | A modeler role for building game models in Blender |
| `images` | `chatgpt` | Generated image assets |
| `image-tool` | `cli`, `chrome` | How the images are made |

## Figma

The interview asks for your Figma link. Big or uncertain work starts as at least three versions on one board, each built on real reference screens. After you pick, the pick becomes components named exactly like the code components, with every colour, spacing and text style bound to variables. The rules include a list of Figma pitfalls learned the hard way. Web projects and Roblox games each get their own parts: screen widths and Mobbin references for web, PC, Xbox and mobile layouts at 960×540 for Roblox.

## Blender modeling

Models start from reference sheets drawn to a measurable contract, are built in Blender against them, checked with measuring tools, and exported as geometry with their maps applied in Roblox. The game's art direction and the constraints for each kind of asset are filled in per game.

## Images

The interview asks whether you want ChatGPT image assets, and if so how:

- CLI: OpenAI's image API from the shell, with your key, billed per image. Any agent can run it.
- Chrome: your logged-in ChatGPT through the Claude in Chrome extension. Only Claude Code can drive it.

Either way, the steps go in `Docs/local/image-generation.md`, which never enters git because it depends on your own accounts.
