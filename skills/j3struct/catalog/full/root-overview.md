{{FULL: one paragraph: what {{PROJECT}} is and who it serves, in the customer's terms. Then one paragraph on the line between what the project owns and what it leaves to others, if there is one. Example: "TicketBase is ticketing infrastructure. Ticketing businesses build their own site with their own AI agent; TicketBase is the backend, the hosting, the checkout, the admin and the door scanner underneath it. Their agent works on design. TicketBase owns everything that has to be correct."}}

{{FULL: one paragraph on the architecture in a sentence or two: what runs, where, how many process types. Example: "The backend is a modular monolith on Node, run as one Docker image with two process types (`api`, `worker`)."}}

{{IF company}}**{{PROJECT}} is the product's name; {{COMPANY}} is the parent company.**{{END}}

The reasons behind all of this are in `Docs/initial/`. Read `Docs/initial/README.md` at the start of a session that touches a system you haven't worked on yet.

<!-- guidance, removed when written:
- Lead with who pays and who uses. Several of the owner's projects have more than one audience (organizer vs client, player vs admin): name each.
- No roadmap, no history. The plan goes in Docs/initial/01-*.md.
-->
