`@{{SCOPE}}/app-core` is the stores (`src/stores/`), hooks (`src/hooks/`) and logic features (`src/features/`) {{PROJECT}}'s apps share. Every app keeps the same `stores/` and `hooks/` shape in its own `src/` (`apps/AGENT.md`); these rules govern both.

# Login

One shared `useAuth()` hook lives here. The login logic lives in the backend. Each app builds only its own login screen.

# stores/

## Rules
- `stores/` holds state that outlives a single component tree or must be shared between unrelated trees: the signed-in session, the popup stack, the splash overlay, a multi-page sign-up flow. State used by one component and its children stays in that component's `logic/use<ComponentName>.ts` hook (`useState`/`useReducer`), not here.
- One store per file, named `<thing>Store.ts` (`authStore.ts`, `popupStore.ts`).
- Two shapes, picked by what the state is:
  - **Layer store** (`authStore.ts`, `popupStore.ts`, `splashStore.ts`): app infrastructure with its own lifecycle (init, async refresh, open/close). A private class (`AuthLayer`, `PopupLayer`) holding state and a listener `Set`, exported as a single instance (`authLayer`, `popupLayer`), exposing `getSnapshot`/`subscribe` and a `use...` hook built on `useSyncExternalStore`. Plain function exports (`popup(...)`, `close(...)`) wrap the instance for call sites.
  - **Zustand store** (`zustand/signUpStore.ts`): unsaved data the person fills in across several pages over time. Lives under `stores/zustand/`, exported as a `use<Thing>Store` hook from `create(...)`. Never data from the API (`apps/ProgrammingStyle.md`, "State").

## Specifics
- State is replaced, never mutated in place. Each update produces a new object or array so snapshots compare correctly.
- Stores call the backend only through {{IF public-packages/npm}}the SDK client or {{END}}`apiLayer.ts` (`packages/app-api/AGENT.md`), and branch on `res.success`. Never throw an expected failure out of a store.
- A store's state and option types live at the top of its own file unless another folder needs them; then they go in `types/native/<system>/` (`apps/AGENT.md`).
- Components never write to a store's internals directly, only through the actions the store exports.

## Live updates (`liveStore.ts`)
The client side of the backend's live updates ({{FULL: the transport, e.g. "Server-Sent Events"}}). One layer store owns every open stream. Nothing else opens a connection.

- Routine refreshes are one entry in `features/liveInvalidation.ts`: an event type and the queries it refreshes. `useLiveEvent(channel, handler)`, inside a component's `logic/` hook, is only for what the map can't express (a live count, a toast). It subscribes for the component's lifetime.
- **Events are signals.** A handler invalidates the react-query keys the event concerns instead of copying the payload into state; REST stays the source of truth. The exception is a live count, which is a value shown as-is.
- **After a reconnect, invalidate every active query.** Events sent while the stream was down are lost.
- **Keep a fallback, not a loop.** While the stream is connected, keep a slow REST check every few seconds. Poll fast only while it's down. Never remove the REST path.
- Event names and payload shapes come from the contract{{IF backend/node-ts}} in `@{{SCOPE}}/shared`{{END}}, never typed here.

# Forms (`useApiForm`)
{{PROJECT}}'s own form hook, on zod; no form library. It checks input with the schema the backend runs and stays inside the stack.

- It checks input with the route's `ParamsZod`{{IF backend/node-ts}} from `@{{SCOPE}}/shared`{{END}}.
- It puts an API error on the field its `code` names, and everything else in a toast.
- {{FULL: what every submit carries, from the backend's rules, e.g. "It sends one `Idempotency-Key` per submit, reused when the same submit is retried. It sends the version the form started from; a save refused for an older version shows who changed it, with a reload." Drop when the backend has neither}}

# hooks/

## Rules
- `hooks/` holds generic React hooks with no knowledge of any one system: measuring an element, a shared clock, scroll locking. If a hook reads one system's data, drives one form, or only makes sense on one screen, it lives in that component's `logic/` (`useEventTicketsSection` in `EventTicketsSection/logic/useEventTicketsSection.ts`), not here.
- Flat. One hook per file, named exactly after the hook (`useElementWidth.ts` exports `useElementWidth`).
- Promote a hook here only once a second, unrelated component tree needs it: the same promotion rule as subcomponents (`apps/ProgrammingStyle.md`, "Components").

## Specifics
- Named export, never a default export.
- A hook returns plain values and callbacks, not JSX.
- If many instances would each start their own timer, listener or observer, share one module-level source through `useSyncExternalStore` that only runs while subscribed (`useNow.ts`) instead of one per caller.
- Reading global state belongs to the store that owns it. Don't add a hook here that just re-exports a store's snapshot.
