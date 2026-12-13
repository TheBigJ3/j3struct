---
factor: public-packages
choice: npm
picked-when: The project publishes packages that other people install in code it doesn't control: an SDK, framework bindings, a CLI, an MCP server
requires: [language/typescript, platform/web-monorepo]
excludes: []
sources: [LateNight-Stelta packages/AGENT.md "Public packages", root AGENT.md "Stack", packages/js/package.json and README.md, Docs/decisions/0010-frontend-systems.md]
---

The rules for packages {{PROJECT}} publishes to npm. They run inside apps {{PROJECT}} can't see or update, so every export is a promise: few dependencies, real semver, no styling, and every behaviour in one framework-free core package (`@{{SCOPE}}/js`) that framework packages only subscribe to. Only LateNight-Stelta had public packages; the rules come from its `packages/AGENT.md`, with organizers generalized to the integrator and their agent, because those packages are read and used by an agent building someone else's site.

## Adds

- `packages/AGENT.md` → the `public-packages` fragment (`append/`): the package table and the rules. It fills `{{APPEND public-packages}}` in the `packages/AGENT.md` that `platform/web-monorepo` writes.
- Root `50-stack`: the public packages' line.

## Full-dynamic slots

- `packages/AGENT.md` → who installs the packages; the initial decision on the SDK; the package table (core `js` first); the flows that live in the core; how the core authenticates; the secret key prefixes a browser package refuses.
- Root `50-stack` → who installs the packages.

## Choices not taken

- Hand-written SDK methods: the core is generated from the OpenAPI spec so it can't drift from the API.
- Logic in each framework binding: a behaviour that exists only in `react` would be missing from every other framework; the core holds it all.
- A browser package that accepts any key and trusts the integrator: secret keys in a browser leak, so the package refuses them and says where they belong.
- Testing only with mocks: a real sandbox catches what a mock agrees with.
- Publishing to a registry other than npm (JSR, a private registry): never used; a sibling choice if needed.
