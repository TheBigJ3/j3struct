---
factor: porting
choice: from-project
picked-when: The new project takes code or rules from an existing project of the owner's
requires: []
excludes: []
sources: [LateNight-Stelta Docs/initial/09-carried-over-and-dropped.md and its "Porting from Adventure World" rule, RobZ "set up from Slash"]
---

TicketBase was ported from Adventure World, and RobZ was set up from Slash. Both times the old project already did much of the work, and the agent had to be told to read the original before rewriting it, and which of its habits were left behind.

## Adds

- `Docs/initial/NN-carried-over-and-dropped.md`: what comes over as-is, what gets fixed on the way in, what's left behind.
- A root `70-team` line making porting the default.

## Full-dynamic slots

- The source project's name and path, and the three tables in the carried-over file.

## Choices not taken

- Copying the old project's folders in at setup: the port happens system by system, each read and fixed on the way in.
