# Contributing

J3Struct carries one person's conventions. To use your own, fork it and change the catalog.

## Using a fork

Point the installer at your fork:

```bash
curl -fsSL https://raw.githubusercontent.com/you/j3struct/main/install.sh | J3STRUCT_REPO=you/j3struct bash
```

While editing, link the installed skills to your checkout so changes apply at once:

```bash
./install.sh --from ~/path/to/j3struct --link
```

## Adding to the catalog

- Read `skills/j3struct/references/catalog-format.md` for the pack format and placeholders, and `AGENT.md` for the rules of this repo.
- Put a rule in the lowest tier it holds for: base if every project needs it, a partial pack if one answer decides it, a full-dynamic slot if it's specific to one project.
- A new choice for an existing question is a sibling folder, such as `platform/expo-mobile/` beside `platform/web-monorepo/`.
- A new question needs a row in `skills/j3struct/references/interview.md` and a row on its type's page in `docs/`.
- Generalize from a real project, named in the pack's `sources:`. Replace product facts with `{{FULL: …}}` slots that keep the original as an example.
- No code comments in shipped code or examples.

Issues and pull requests are welcome.
