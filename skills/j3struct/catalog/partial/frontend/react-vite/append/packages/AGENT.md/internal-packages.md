# Internal packages

| Package | Holds |
|---|---|
| `app-ui` | Components {{PROJECT}}'s apps share (`packages/app-ui/AGENT.md`) |
| `app-api` | The API layer {{PROJECT}}'s apps share (`packages/app-api/AGENT.md`) |
| `app-core` | Stores and hooks {{PROJECT}}'s apps share (`packages/app-core/AGENT.md`) |

- Marked `"private": true` and never published.
- Used only by `apps/*`.{{IF public-packages/npm}} Public packages never import them.{{END}}
- Promote code here only once a second app needs it. Until then it lives in the app, in the same folder shape.
