# Generating images

Local to this machine: not in git, because it depends on {{OWNER}}'s own accounts and tools.

{{FULL: what images this project generates, e.g. Slash: icons, concept art and other UI images; RobZ: reference sheets, icons and concept art; TicketBase: photos and flyers for designs}} are made with ChatGPT's image model, the way the steps below say.

- Before writing a prompt, read {{FULL: what sets the look of a generated image, e.g. Slash: `docs/ui/style.md`, the icon prompt guide and the existing art in `assets/UI`}}. Don't invent a new direction.
{{IF ui-design/figma}}- Images for a design follow `Docs/design/AGENT.md` (icons: Icons; Roblox images: `Docs/design/roblox.md` → Images).
{{END}}{{IF models/blender-modeler}}- Reference sheets for models come from the prompts in `modeler/` (`modeler/README.md`); don't invent a new layout.
{{END}}- Images use fictional names and brands, never a real organization's, person's or logo. A logo is composited afterwards, never drawn by the image model.
- Check the file (`file`, alpha channel) and view it full size before using it. Then move it to {{FULL: where generated images go, e.g. RobZ: the owning asset's folder under `assets/` (`assets/AGENT.md`); TicketBase: uploaded to Figma with `upload_assets`}}.

{{APPEND image-steps}}
