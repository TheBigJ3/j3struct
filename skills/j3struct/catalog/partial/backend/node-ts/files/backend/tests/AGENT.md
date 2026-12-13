# Rules
- `tests/` mirrors the source tree 1:1: `tests/api/<same path>.test.ts`, `tests/middleware/<file>.test.ts`, `tests/services/<tier>/<system>/<file>.test.ts`, `tests/mq/jobs/<system>/<file>.test.ts`, `tests/loaders/<file>.test.ts`, `tests/modules/<file>.test.ts`. Never flatten them into one folder or regroup by "test type".
- A test targets its unit directly (the route's `handler`, the service function, the job's `handler` or `producer`) and mocks what it depends on (`loaders/` singletons, other `services/` calls) with `vi.mock`. It never starts a real database, Redis or HTTP server; that's what keeps the suite fast enough to run on every change.
- Test what's unpredictable about the feature: the branches, conditions and edge cases unique to the code being written, that could plausibly be gotten wrong. Don't spend a test proving something guaranteed elsewhere:
  - Don't test that zod rejects a wrong type, that drizzle produces correct SQL, or that Express dispatches to the right handler: those are the library's guarantees. Don't test a straight pass-through with no branch in it.
  - Do test every branch the unit has: each `UserError` path and which code it throws, each boundary the business logic imposes (zero, negative, exactly at a limit), and every compare-and-set outcome: the write applies when the expected prior state matches, and no-ops (no side effect fires) when it doesn't, e.g. a replayed job or a duplicate request.
  - If TypeScript already makes the bad state unrepresentable, a runtime test re-proving it is noise, not coverage.

# Specifics
- One `describe` per unit under test, named for the exported function; one `it` per distinct scenario, named for the behavior asserted, not the input (`"no-ops when the compare-and-set matches zero rows"`, not `"test with empty array"`).
- Assert on a side effect's exact arguments (`expect(accountDelete).toHaveBeenCalledWith(…)`), not just that it fired: a mock called with the wrong payload is exactly the bug this catches.
- When the unit calls another `services/` function as a side effect (a metric, a next job's `producer`), mock that dependency and assert on it directly, rather than on the state it would eventually produce.
- A dependency documented as "must not fail the caller" gets that contract tested: the unit resolves or throws the same way whether the dependency succeeds or rejects.
- A new route, service function or job gets its test in the same PR, at the mirrored path. A change with no new branch (a rename, a type-only edit) doesn't need one.
