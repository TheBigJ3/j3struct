---
factor: image-tool
choice: chrome
picked-when: Images are generated in the owner's logged-in ChatGPT through the Claude in Chrome extension
requires: [images/chatgpt]
excludes: []
sources: [RobZ and Slash CLAUDE.md "Generating images in ChatGPT", Slash docs/guides/thumbnail-generation.md, RobZ modeler/README.md]
---

Uses the ChatGPT subscription already logged in, through Claude in Chrome, as Slash, RobZ and TicketBase did. The steps and pitfalls were learned the hard way (a newline sending early, CSP blocking a localhost receiver, a restored draft merging two prompts), so they are kept whole. Only Claude Code has Claude in Chrome, so the pointer goes in the root `CLAUDE.md`.

## Adds

- The steps and pitfalls, into `Docs/local/image-generation.md`.
- Root `CLAUDE.md` section `90-images`: a pointer to the local doc.

## Full-dynamic slots

None.

## Choices not taken

- See `image-tool/cli`.
