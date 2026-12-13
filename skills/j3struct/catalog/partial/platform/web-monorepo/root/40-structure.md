npm workspaces monorepo, run through `turbo`:

{{IF backend/node-ts}}- `backend/`: the one backend. {{FULL: its process types, e.g. "API and worker processes from the same code"}}.
- `shared/`: `shared/src/types` is the one contract the backend and {{PROJECT}}'s own apps import. Never duplicate a shape that lives there.
{{END}}{{IF frontend/react-vite}}- `apps/`: {{PROJECT}}'s own frontends ({{FULL: the app folder names and anything in apps/ that isn't a React app, e.g. "`landing`, `dashboard`, `console`) and the site router (`edge`"}}).
{{END}}- `packages/`: {{FULL: what packages/ holds, e.g. "the public packages organizers install (`@ticketbase/js`, `@ticketbase/react`) and the internal packages TicketBase's apps share". Drop the line while the project has no packages}}.
- `infra/`: {{FULL: the infrastructure code, e.g. "AWS CDK"}}.
- `Docs/`: decisions, requirements and how-to. See "Docs" below.
