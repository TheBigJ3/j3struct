## Steps: OpenAI's image API from the shell

Through OpenAI's image API with {{OWNER}}'s key. This is billed per image on the API account, not covered by the ChatGPT subscription.

- The key is read from `OPENAI_API_KEY`, set {{FULL: where the key is kept on this machine, e.g. "in `~/.zshrc`" or "in the macOS keychain, read with `security find-generic-password -s openai -w`"}}. It is never written into the repo, a command saved in it, or a log.
- The model is `{{FULL: the image model, e.g. gpt-image-1}}`. Check OpenAI's model list when a request is refused for the model name.

1. Write the prompt as one paragraph: subject first, then the style rules.
2. Generate:
   ```bash
   curl -fsS https://api.openai.com/v1/images/generations \
     -H "Authorization: Bearer $OPENAI_API_KEY" \
     -H "Content-Type: application/json" \
     -d "$(jq -n --arg prompt "$PROMPT" --arg model "{{FULL: the image model}}" \
       '{model: $model, prompt: $prompt, size: "1024x1024", background: "transparent", output_format: "png"}')" \
     | jq -r '.data[0].b64_json' | base64 --decode > "$OUT"
   ```
3. With reference images, send them to `https://api.openai.com/v1/images/edits` as a multipart form instead: `-F model=… -F prompt="$PROMPT" -F "image[]=@reference.png"`, one `image[]` per reference.
4. Check the name in `$OUT` is free before writing it.

## Pitfalls

- **An empty or 0-byte file** means the request failed and `jq` printed `null`: run it again without the pipe to read the error.
- **A refusal is solved in the prompt, never by stripping what the image needs:** say what the image is for, and rephrase the part that may have triggered it.
