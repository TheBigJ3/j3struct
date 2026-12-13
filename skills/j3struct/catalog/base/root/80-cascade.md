Every `AGENT.md` governs the folder it sits in and everything below it.

**Before you create or edit a file, and before answering a question whose answer depends on conventions, read the whole chain of `AGENT.md` files from the repository root down to that file's own folder.** Root first, deepest last.{{IF language/typescript}} Also read the side's `ProgrammingStyle.md`.{{END}}

**Every file in the chain applies.** Follow every rule in all of them, not only the deepest one's. Only when two rules conflict does one give way: the rule in the file read last wins.

Editing `{{FULL: a real file path several folders deep in this project, e.g. backend/mq/workers.ts}}` means reading:

```
{{FULL: the AGENT.md chain for that path, one per line, root first}}
```

- Read the chain **before** the first edit, not after, and not "if something looks unclear".
- Read the files themselves. Do not rely on memory, on summaries, or on another agent's report.
- Touching files in several folders means reading several chains.
- Discover the chain by listing `AGENT.md` files along the path; don't assume only the ones in this example exist.
- Only folders with rules of their own get an `AGENT.md`. Never add a `CLAUDE.md` below the root, and never an empty or restating `AGENT.md`.
- A convention goes where it is always read: in the chain or in a `ProgrammingStyle.md`, never behind a pointer to another file.
