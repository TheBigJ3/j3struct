{{FULL: the web surfaces, as the surfaces table with "Domain" as its first column: one row per domain or path a person opens, the workspace that builds it, and who uses it. Every web project has at least the API and one app; a surface served under another's domain is a path on it. Example from TicketBase:

| Domain | Workspace | Who uses it |
|---|---|---|
| `ticketbase.ai` | `apps/landing` | the public: marketing, pricing, sign-up entry |
| `app.ticketbase.ai` | `apps/dashboard` | organizations: running events and the developer side (projects, keys, domains, deploys) |
| `console.ticketbase.ai` | `apps/console` | TicketBase staff only, behind Cloudflare Access |
| `door.ticketbase.ai` | `apps/door` | door staff: the scanner, its own simple app, built to become a mobile app |
| `api.ticketbase.ai` | `backend/` | the dashboard, the console, the scanner, and every organizer site through the SDK |
| `*.ticketbase.site` and organizer domains | `apps/edge` | clients, on the sites organizers' agents build |
| `/_secure/` on every organizer site | `apps/secure` | clients: TicketBase's hosted login (and checkout next), served by `apps/edge` |
}}
