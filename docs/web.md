# Web projects

[Back to README](../README.md)

| Factor | Choices | What you get |
|---|---|---|
| `platform` | `web-monorepo` | npm workspaces and turbo: `backend/`, `shared/`, `apps/`, `packages/`, `infra/` |
| `language` | `typescript` | Naming, error catalogs, settings and type placement, shared by every TypeScript side |
| `backend` | `node-ts` | Node running TypeScript directly, Express, drizzle and Postgres, BullMQ |
| `frontend` | `react-vite` | React 19 with the compiler, Vite, Tailwind plus per-component `.css`, react-query, zustand |
| `tenancy` | `single`, `multi` | Rules for one customer's data, or many customers sharing one system |
| `public-packages` | `npm` | Rules for an SDK other people install |

## Backend

- Routes, jobs, queues, errors and permissions register themselves by existing. Adding one never means adding a line to a list in another file.
- Every part of a feature is found from its name: the route path matches the file path, and the logic, tables, errors and tests sit at matching paths.
- Each request has a database round-trip budget, counted and enforced.
- Code is written as if three copies run at once and one is about to be killed: no in-memory state between requests, no local files, no in-process timers.

## Frontend

- Every component is a folder: `ComponentName.tsx` renders, `logic/` holds everything else, `.css` holds what Tailwind shouldn't.
- Responsive sizing lives in CSS, never Tailwind breakpoints. Every screen works from 320 px wide up.
- Every control shows it can be pressed. Motion comes from one timing file and one user setting.
- API data stays in react-query, never copied into state.

## Tenancy

Multi-tenant projects put the tenant id first in every index, use row-level security, pass the tenant through every service call and job, and never need a deploy to add a tenant.

## Public packages

Few dependencies, real semver, no styling, logic in the core package with framework bindings kept thin, and a README written for the agent of whoever installs it.
