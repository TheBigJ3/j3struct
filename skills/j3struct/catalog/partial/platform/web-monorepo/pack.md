---
factor: platform
choice: web-monorepo
picked-when: The project is a web product with more than one deployable part (a backend, apps, packages, infrastructure) kept in one repository
requires: [language/typescript]
excludes: []
sources: [LateNight-Stelta root package.json, turbo.json, tsconfig.base.json, .nvmrc, .gitignore, AGENT.md "Structure" and "Surfaces and domains", infra/AGENT.md; SteltaBrain Platform root package.json, turbo.json, tsconfig.base.json, .nvmrc, AGENT.md "Domains" and "Structure"]
---

The repository shape both of the owner's multi-part web projects used: npm workspaces run through turbo, with `backend/`, `shared/`, `apps/`, `packages/`, `infra/` and `Docs/` at the root. `turbo.json`, `tsconfig.base.json` and `.nvmrc` were byte-for-byte the same in LateNight-Stelta and SteltaBrain, so they are copied as they are. Everything lives in one repo so the contract in `shared/` changes in the same commit as the backend and every app that types against it, and turbo builds a workspace's dependencies before it.

## Adds

- `package.json`: the root workspace list (only the workspaces the project's packs bring) and the turbo scripts. Versions are LateNight-Stelta's; take the current ones at setup.
- `turbo.json`, `tsconfig.base.json`, `.nvmrc`, `.gitignore`: copied as they are.
- `packages/AGENT.md`: the line naming which `ProgrammingStyle.md` covers `packages/`, then the `{{APPEND public-packages}}` and `{{APPEND internal-packages}}` markers that `public-packages/npm` and `frontend/react-vite` fill. Neither pack owns the file, because each can be in a project without the other.
- `infra/AGENT.md`: the CDK rules: nothing by hand, one stack per concern, one typed config per stage, retained stateful resources, secrets set out of band, tags, `cdk diff` in the PR.
- Root `30-surfaces`: the domain → workspace → who table.
- Root `40-structure`: one line per top-level folder.
- Root `50-stack`: the hosting seed.

## Full-dynamic slots

- Root `30-surfaces` → the whole table: one row per domain or path, from the interview's surfaces question.
- Root `40-structure` → the backend's process types, the app folder names, what `packages/` holds, the infrastructure tool.
- Root `50-stack` → where compute, data and sites run.
- `packages/AGENT.md` → which `ProgrammingStyle.md` covers `packages/` when `frontend/react-vite` isn't in the project.
- `infra/AGENT.md` → the cloud, the initial decision's number, the stacks, what each service scales on, what infra deliberately leaves out.

## Choices not taken

- pnpm or yarn workspaces, nx: every source repo used npm workspaces and turbo.
- A `clients/` workspace with one design-only folder per customer (SteltaBrain): dropped in TicketBase's pivot, when organizers began building their own sites. A project that designs sites for its customers would add it back as a sibling choice.
- One app with `frontend/` and `backend/` side by side and no workspaces (Adventure World): kept for single-product repos as a sibling choice, not this one.
- Cloudflare Pages for every web app with no infra code (SteltaBrain's hosting line): replaced by CDK-managed AWS behind Cloudflare. A project with no infrastructure of its own drops `infra/`.
- Terraform or Pulumi instead of CDK: never used; the infra rules are CDK's. Another tool would be a sibling choice of its own factor.
