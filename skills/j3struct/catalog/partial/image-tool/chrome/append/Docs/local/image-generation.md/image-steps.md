## Steps: ChatGPT in Chrome

Through {{OWNER}}'s logged-in ChatGPT (`https://chatgpt.com/`) and Claude in Chrome.

1. Open a new tab at `https://chatgpt.com/`. Attach any reference images through the page's file input. Click the composer, type the prompt and press Return.
2. Write the prompt as one paragraph, because a newline sends it early. Subject first, then the style rules. To insert a long prompt without typing it, use `document.execCommand('insertText', …)` on `.ProseMirror`.
3. Wait about 40–60 s for the "Polishing details" bar to finish, then take a screenshot to check the result.
4. The image is a `blob:` `<img alt="Generated image N">` (1254×1254 RGBA PNG with real transparency). To pull it, use JS that creates `<a download="<name>.png" href=img.src>` and clicks it. It saves to `~/Downloads/<name>.png`. Check that the name is free first.
5. Close the tab when done. The chat stays in {{OWNER}}'s ChatGPT history.

## Pitfalls

- **Posting the blob to a localhost receiver doesn't work:** ChatGPT's CSP blocks it. Returning it as base64 through tool output is too large. The `<a download>` is the way.
- **A new chat's composer restores the last unsent draft from any tab.** Clear it (`execCommand('selectAll')`, then `'delete'`) before inserting a prompt, or two prompts go out as one.
- **A download that saves nothing** means the chat page stalled: reload the chat and download again.
- **Edit keeps the canvas; a message redraws it.** ChatGPT's Edit button on an image repaints the same canvas, so shapes stay where they are; a plain message draws a new picture with changed shapes.
- **In-chat edits keep the old composition.** For a pose or layout fix, open a fresh chat and attach the last version as the layout reference. For a small defect, use the Erase brush at its smallest size, then describe the fix.
- **A refusal is solved in the chat, never by stripping what the image needs.** Ask what in the request may have triggered it, give the context (what the image is for), and have ChatGPT re-ask the image model in its own wording. A chat that keeps refusing can be locked by its history: open a new chat with the references and ChatGPT's revised request.
