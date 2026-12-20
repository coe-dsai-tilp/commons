# How this matches the rbac repository

`coe-dsai-tilp/rbac` on `develop` holds Team 1's layer: `access_check()`,
`user_permissions()`, row-level security on nine tables, and three database
roles. This tree provisions exactly those roles, or the application cannot
connect.

Read from the repository, not from a summary:

| Role | Created by | Login | What Terraform does |
|---|---|---|---|
| `commons_migrator` | an operator, outside a migration (`docs/db-roles.md`) | yes | Creates it as the RDS master's first act, gives it `CREATE` on `public` and, where the cluster allows it, ownership of the schema. Password in `${name}/db/migrator` |
| `commons_app` | `migrations/20261221000100_runtime_roles.sql` (NOLOGIN group) | no | Creates it first where it can, so the migration's `IF NOT EXISTS` is satisfied either way |
| `commons_worker` | same migration (NOLOGIN group) | no | Same |
| `commons_api` | this tree | yes | Login user, member of `commons_app`, `statement_timeout = 15s` |
| `commons_worker_login` | this tree | yes | Login user, member of `commons_worker`, `statement_timeout = 120s` |
| `forum_app`, `forum_worker` | `src/forum/migrations/20261216000000_baseline.sql` | no | Created first if possible; the migrations create them otherwise |
| `forum_api`, `forum_worker_login` | this tree | yes | Login users, members of the forum groups |

The group roles hold the grants. A login user holds nothing of its own, so
changing what a service may do is one `GRANT` on the group, not four.

## Three things that did not line up, and what was done

### 1. The `is_minor` refresh cannot run as a runtime role

The design's hourly task refreshes `is_minor` by updating `app_user`. In rbac:

- `commons_app` has `UPDATE` on `app_user`, but RLS limits it to the caller's
  own row (`app_user_update`), and a worker job has no caller.
- `commons_worker` has `SELECT` on `app_user` and no `UPDATE` at all.

So the maintenance job connects as `commons_migrator`. That works today, and it
is what the design already does for audit retention.

**The better fix, in the rbac repository:** a `SECURITY DEFINER` function owned
by the migrator, in the shape `audit_event_ensure_partitions()` already has:

```sql
CREATE FUNCTION refresh_is_minor() RETURNS int LANGUAGE sql SECURITY DEFINER AS $$
  WITH updated AS (
    UPDATE app_user SET updated_at = now()
     WHERE is_minor IS TRUE
       AND date_of_birth <= ((now() AT TIME ZONE 'Asia/Kolkata')::date - interval '18 years')::date
    RETURNING 1)
  SELECT count(*)::int FROM updated;
$$;
REVOKE ALL ON FUNCTION refresh_is_minor() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION refresh_is_minor() TO commons_worker;
```

Then the job could run as `commons_worker_login` and this tree would not need
the owner for the hourly task. Not done here: it is a migration in another
repository, and it belongs with the RLS work that made it necessary.

### 2. `statement_timeout` on the group role does not reach the login user

`20261221000100_runtime_roles.sql` sets `statement_timeout` on `commons_app`
and `commons_worker` with `ALTER ROLE ... SET`. A role setting applies to the
role that is set; a member does not inherit it. So this tree sets the same
timeouts on each login user as well. If rbac moves the setting, change it in
both places or the login keeps the old value.

### 3. The migrator needs `CREATEROLE`, or the roles have to exist first

`20261221000100_runtime_roles.sql` creates `commons_worker` if it is missing, so
the migrating role needs `CREATEROLE`. This tree grants it where the cluster
allows, and also creates the four group roles before the migrations run, so the
migration takes its `IF NOT EXISTS` path and the grant is not load bearing.

## Connection pooling

`docs/db-roles.md` in rbac says a pooler belongs in front of PostgreSQL, in
transaction mode, with explicit pool sizes, and notes that transaction mode is
compatible with the `SET LOCAL` the row policies rely on.

This tree does not run one. Adding it is an instance with pgbouncer, a
`pg_hba.conf` that trusts the VPC, one pool per service, and a changed host in
each secret. Worth doing before the connection alarm in `modules/database`
starts firing, not before.
