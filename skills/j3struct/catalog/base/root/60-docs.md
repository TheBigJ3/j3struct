The test for writing anything down: **could an agent learn this by reading the code?** If yes, it does not get written down.

## What gets documented
- **Decisions:** what was chosen, why, and what was rejected. A future reader should understand why a system is the way it is before changing it.
- **Requirements:** what a system must do that the code can't show on its own, like money rules, legal constraints, and limits people rely on.
- **How to use or operate a system:** setup, running locally, deploying, rotating keys, recovering from an incident.
- **Contracts with the outside world:** a public API, webhooks, an SDK, file formats. Outside agents can't read our code.

## What never gets documented
- What a component looks like, its props, its layout, or its styling. The code is the source.
- What a function or file does, step by step. Names and structure carry that.
- Lists of files in a folder, or a tree of the repo beyond the table in "Structure".
- Summaries of a task or a session ("what I changed", "implementation notes", `CHANGES.md`, `NOTES.md`, `PLAN.md`).
- A README per feature or per component.
- Tuning values: limits, timings, prices, odds, sizes. Name the constant and its file instead, and describe the behaviour in words, so a tuning change never makes a doc wrong. Numbers that may stay: platform limits, with the date they were checked, and fixed contracts that code and outside parties must agree on (units, file formats, save layouts, public codes). `Docs/initial/` and `Docs/decisions/` may give example numbers, marked as examples, until the system is built.
- History: no "was", "used to", "replaced", "V2", or superseded designs. Write only the current state. A date stays only where it bounds a fact that expires, or dates the owner's words.
- Plans and to-do lists. Something not built is one line: "Not built: …". The open decisions go in the open-questions file.
- Copies of config tables or full API listings. Point at the file.

## Where docs live
| Place | Holds |
|---|---|
| `Docs/initial/` | The founding decisions. Edited when one of them changes, never appended to with new topics. |
| `Docs/decisions/` | Every later decision, one file each: `NNNN-short-name.md`, written in the shape of `Docs/initial/`. |
| `Docs/systems/` | How a cross-cutting system behaves and how to use it, when that spans many files. One file per system. |
| `Docs/runbooks/` | Step-by-step operations: setup, deploy, migrate, rotate a key, handle an outage. |
| `Docs/local/` | Notes tied to this machine or {{OWNER}}'s own accounts: logins, local tools, how images are made here. Never committed; it is in `.gitignore`. Read it the same as any doc when a rule points at it. |
{{IF ui-design}}| `Docs/design/` | How designs are made (`Docs/design/AGENT.md`) and where everything lives in the design files (`organization.md`). Read `Docs/design/AGENT.md` before any design work. |
{{END}}| `AGENT.md` files | Rules for writing code in that folder. Rules only, never a description of the folder's contents. |

- Create a folder in `Docs/` only when its first file is written.
- When code changes a decision, update the decision doc in the same commit.
- Keep each doc short and plain. Tables for comparisons, a sentence of reason per decision. Lead with the rule or the result; the reason follows in one sentence.

## Shapes
| Doc | Shape |
|---|---|
| `Docs/initial/` and `Docs/decisions/` | A short summary; a **Decision / Why / Rejected** table; detail only where the table isn't enough; then "Not confirmed" (Claude's picks) and "Not decided", when there are any |
| `Docs/systems/<system>.md` | One paragraph on what the system is for; its rules and expected results in words (the order things happen, who is authoritative, which constant controls it); how it connects to other systems; pitfalls, each with cause and fix; how it is tested. Name the entry file and its main functions, never every function |
| `Docs/runbooks/` | Prerequisites; numbered steps a reader can follow without guessing; how to check each result; a troubleshooting table (symptom, cause, fix) |
- Decisions are {{OWNER}}'s. Anything an agent proposed is marked "Claude's pick, not confirmed" until {{OWNER}} confirms it. Anything not written down is undecided; never fill a gap with an invented rule.
- A rule learned the hard way goes into the file that owns it, as the rule with its reason in one line.
- The same fact never lives in two docs. Keep it in its owner and link to it with a full repo path in backticks.
