---
factor: images
choice: chatgpt
picked-when: The owner wants image assets (icons, concept art, reference sheets, photos for mocks, marketing art) generated with ChatGPT's image model
requires: []
excludes: []
sources: [RobZ CLAUDE.md "Generating images in ChatGPT", Slash CLAUDE.md "Generating images in ChatGPT", Slash docs/guides/thumbnail-generation.md, RobZ modeler/README.md, LateNight-Stelta memory "images via ChatGPT"]
---

Slash, RobZ and TicketBase all generated their images in ChatGPT. How it's done depends on the owner's own accounts and this machine, so it lives in a local doc that is never committed (the owner's rule). This pack writes what every method shares: what gets generated, what sets its look, where the files go. The method's steps come from the `image-tool` pack, asked right after this one.

## Adds

- `Docs/local/image-generation.md` (gitignored through `Docs/local/`): what is generated, what to read before a prompt, where finished files go, and an `{{APPEND image-steps}}` marker the `image-tool` choice fills.

## Full-dynamic slots

- What images the project generates, what to read before writing a prompt, where finished images go.

## Choices not taken

- Committing the image steps to the repo (as Slash and RobZ did in `CLAUDE.md`): they name the owner's own logins and keys, which a clone shouldn't carry.
- Per-kind prompt guides (Slash's icon guide, its thumbnail idea gate): one game's style; a project writes its own beside the art they govern.
