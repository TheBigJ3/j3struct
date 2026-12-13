
# Multi-tenant

- Every table holding tenant data has the tenant id column, `{{FULL: the drizzle column, e.g. environmentId: text("environment_id").notNull()}}`, first in every composite index, with a row-level security policy on `{{FULL: the session setting the policy reads, e.g. current_setting('app.environment_id')}}`.
- Tenant tables end their table settings with `tenantPolicy("<table>")` from `general.ts`, which turns on row-level security for the role tenant requests run as. Drizzle doesn't write grants, so the migration that adds the table also adds `GRANT SELECT, INSERT, UPDATE, DELETE ON "<table>" TO "{{FULL: that role, e.g. ticketbase_tenant}}"` by hand. Without the grant, every request on that table fails; without the policy, the role sees every tenant.
- A reference between tenant rows is a composite foreign key on the tenant id and `id`, so a row can never point into another tenant.
- Platform tables are global and have no tenant id: {{FULL: the platform tables and their folder, e.g. "`users`, `user_sessions`, `organizations`, `roles`, `projects`, `api_keys`, in `schemas/platform/`"}}.
- No foreign keys from one tenant's rows to another's, and none from tenant tables to platform tables, so a tenant can be copied to its own database.
