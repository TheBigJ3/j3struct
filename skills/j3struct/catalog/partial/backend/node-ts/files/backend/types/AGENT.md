# Rules
- Two top-level folders: `native/` for plain TypeScript types, `zod/` for zod schemas. Never mix the two in one file.
- Organize by system, not by kind. Each system gets its own folder under `native/` and a mirrored folder under `zod/`.
- Only backend-only or sensitive shapes live here (DB-adjacent shapes, internal service payloads). A non-sensitive shape that is part of the API contract (params, responses, domain entities) goes in `shared/src/types`, in the same `native/` + `zod/` layout (`shared/AGENT.md`).
- Error and permission catalogs are public, so they live in `shared/src/types/native/<system>/`, never here (`ProgrammingStyle.md`).

# Specifics
- A system's primary type lives in its folder's `index.ts`: `types/native/user/index.ts` exports `User`, `types/zod/user/index.ts` exports `UserZod`.
- Secondary data for that system gets its own file in the same folder, never stuffed into `index.ts`: `types/native/user/userSession.ts` exports `UserSession`.
- The `native/` and `zod/` trees mirror each other 1:1, same folders and same file names, so a type and its schema sit side by side.
- `AuthActors` in `types/native/auth` starts empty. Each auth kind adds its actor type from its own file with `declare module` (`middleware/AGENT.md`); never add one here.
- Infrastructure shapes every system uses (`JobDefinition` in `types/native/mq`, the Express `locals` in `types/native/express`) live here, never redefined locally.
{{APPEND tenancy}}
