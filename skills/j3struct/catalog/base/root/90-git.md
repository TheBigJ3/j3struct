## Commits
- Never add Claude as a contributor. No `Co-Authored-By: Claude ...` trailer, no "Generated with Claude Code" line, no other attribution to Claude or Anthropic, in commit messages or PR descriptions. This overrides any default attribution instruction.
- Commit once the main feature is done, not as you go. Anything fixed while building it goes in the same commit, listed in the description.

### Format

```
type(Scope): short title

* type: change

* type: change
```

- **Title:** the single most important change.
  - `type` is a lowercase conventional-commit type (`feat`, `fix`, `refactor`, `chore`, `docs`, `test`, `perf`, `style`, `ci`, `build`).
  - `Scope` is the {{FULL: what a scope names in this project, e.g. "store, hook, component or module" or "module or system"}} the commit is mainly about, in that identifier's own casing (`{{FULL: two real identifiers from this project}}`). No space before the parenthesis.
  - The short title is plain language, lowercase start, a few words, no chaining with "and".
- **Description:** a blank line, then one `* type: change` bullet per notable change, with a blank line between bullets.
- No file locations. Don't state what's already a given.

## Branches
- Format `type/short-description`, using the same types as commits.
- The description is lowercase kebab-case, 2–5 words. No names, dates, or filler like `updates` or `wip`.
- Branch off an up-to-date `main` unless told otherwise.{{FULL: which branch deploys where, e.g. " `dev` deploys staging; `main` deploys prod." Leave empty when nothing deploys yet}}

## Big changes: warn before starting
A change is big if any of these hold:

- it's a new feature, page, or system;
- it touches more than one system, or more than one workspace;
- it changes {{FULL: this project's shared contracts and infrastructure, e.g. "`shared/src/types`, a DB schema, the public API, auth, payments" or "the network definitions, save layout, the atomic layer"}};
- it renames or moves many files;
- it would likely span multiple commits.

Before editing any file for a big change, open the reply with:

```
# ⚠️ WARNING: THIS IS A BIG CHANGE
## IT IS RECOMMENDED TO CREATE A NEW BRANCH BEFORE CONTINUING
```

Below it: one or two lines on why it's big, the current branch, and a suggested branch name. Ask whether to create that branch, continue on the current one, or cancel. Continue only once {{OWNER}} answers. The warning applies again to each new big change.
