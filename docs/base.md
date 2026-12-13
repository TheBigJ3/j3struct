# Every project

[Back to README](../README.md)

These rules go into every project, whatever it's built on. They were the same, nearly word for word, in all five source projects.

## Working rules

- No code comments. Names and structure carry the meaning.
- Function names follow `{system}{Action}{Context}` (`orderGetTotal`, `islandLoadChunk`), so a name in a stack trace finds exactly one definition.
- Performant by default: built as fast as it can be without dropping requested features. Removing or changing a feature for speed needs the owner's approval, unless the request makes clear that's wanted.
- Change only what was asked for, and list the rest as follow-ups.
- Don't invent product concepts. Build what the owner asked for or a decision doc lists.
- Code that predates a rule is not a precedent.
- Decisions belong to the owner. Anything an agent proposed stays marked "Claude's pick, not confirmed" until confirmed.

## Docs

The test for writing something down: could an agent learn it by reading the code? If yes, it isn't written.

| Folder | Holds |
|---|---|
| `Docs/initial/` | The founding decisions, each as a Decision / Why / Rejected table |
| `Docs/decisions/` | Every later decision, one numbered file each |
| `Docs/systems/` | How a cross-cutting system behaves |
| `Docs/runbooks/` | Step-by-step operations |
| `Docs/local/` | Notes tied to one machine or one person's accounts, kept out of git |

Docs never hold file lists, change summaries, per-feature READMEs, history, plans or tuning numbers.

## Git

- Commits use `type(Scope): short title`, then one `* type: change` bullet per notable change.
- Branches use `type/short-description`.
- Before a big change (a new system, several workspaces, a shared contract), the agent warns and suggests a branch.
- Commits happen only when asked, and never carry AI attribution.
