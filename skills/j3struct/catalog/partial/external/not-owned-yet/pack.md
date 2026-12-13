---
factor: external
choice: not-owned-yet
picked-when: The project will deploy, publish or register something outside the laptop (domains, cloud resources, packages, store listings), and the names or accounts are not final yet
requires: []
excludes: []
sources: [LateNight-Stelta AGENT.md "No domains are owned yet", memory "warn before real deployment"]
---

TicketBase's domains were placeholders while the code already named them everywhere. An agent told to "deploy it" would have created real resources under names that might change. This pack adds the stop.

## Adds

- A root `10-overview` paragraph listing the placeholder names and the stop rule.

## Full-dynamic slots

- Which names are placeholders, and which actions count as external for this project.

## Choices not taken

- No pack (`external/owned`): once names and accounts are final, delete the paragraph.
