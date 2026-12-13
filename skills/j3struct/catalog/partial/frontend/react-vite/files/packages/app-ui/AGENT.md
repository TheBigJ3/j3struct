`@{{SCOPE}}/app-ui` holds the `template/`-level components {{PROJECT}}'s apps share: buttons, inputs, modals, anything with no knowledge of a specific feature. If a component reaches into one particular feature's data or only makes sense on one screen, it doesn't belong here.

Every component here follows the "Components" section of `apps/ProgrammingStyle.md`, the same rules as every app's `src/components/`.
