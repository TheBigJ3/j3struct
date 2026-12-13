---
factor: image-tool
choice: cli
picked-when: Images are generated from the shell through OpenAI's image API with the owner's key
requires: [images/chatgpt]
excludes: []
sources: [the owner's choice in J3Struct's interview, December 2026]
---

Generates from the shell, so any agent can make images without a browser, and several can run at once. Billed per image on the API account rather than covered by the ChatGPT subscription. The pointer goes in the root `AGENT.md`, since every agent can follow it.

## Adds

- The steps and pitfalls, into `Docs/local/image-generation.md`.
- A root `70-team` line pointing at the local doc.

## Full-dynamic slots

- Where `OPENAI_API_KEY` is kept on this machine, and the model name.

## Choices not taken

- `image-tool/chrome`: the subscription in the browser; only Claude Code can drive it.
