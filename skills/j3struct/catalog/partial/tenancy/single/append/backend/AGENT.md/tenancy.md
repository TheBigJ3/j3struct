- Brand details the backend does need (a sender name, a domain) are read from env or stored data, never written into code.

# Single tenant

The backend serves one {{FULL: who it serves, e.g. "organizer, Adventure World"}}.

- There is no tenant id, tenant context or row-level security. Services take plain arguments and use the `db` from `postgresLoader`.
- {{FULL: whether others may share this backend later and what that keeps out of code, e.g. Adventure World: "The backend is planned to serve future clients, each with its own frontend, so nothing tied to this organizer goes in it"; drop the line when none are planned}}
