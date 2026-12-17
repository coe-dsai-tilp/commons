# Conduct: database migrations

Rules for changing the database schema. Companion to [conduct.md](conduct.md).
The schema follows [data-model.md](data-model.md) and the API in
[api.md](api.md).

## Tool

- [dbmate](https://github.com/amacneil/dbmate). One binary, no JVM, plain SQL.
- Migrations live in `src/migrations/`. The schema dump is `src/schema.sql`.
- PostgreSQL 16 or later _(assumed)_.
- The connection comes from `DATABASE_URL`. Never commit it.

```sh
export DBMATE_MIGRATIONS_DIR=src/migrations
export DBMATE_SCHEMA_FILE=src/schema.sql

dbmate new add_run_tags   # new file
dbmate up                 # apply pending, then dump the schema
dbmate status
dbmate rollback           # development only
```

## Files

- Name: `YYYYMMDDHHMMSS_short_name.sql`, as `dbmate new` makes it.
- One concern per file.
- Every file has `-- migrate:up` and `-- migrate:down`.
- A migration that has reached `develop` and run anywhere shared is never
  edited. Write a new one.
- Commit `src/schema.sql` with the migration, so review sees the result.

## Locks and transactions

- dbmate runs each migration in one transaction. Keep it that way.
- Start every up and down block with `SET LOCAL lock_timeout = '5s';`. `LOCAL`
  stops it leaking to the next migration on the same connection.
- `CREATE INDEX CONCURRENTLY` cannot run in a transaction. Give it a file of its
  own, with `-- migrate:up transaction:false`, and one statement. Use
  `SET lock_timeout` there, without `LOCAL`. This is only needed on tables that
  already hold data.
- If a concurrent build fails it leaves an invalid index. Drop it and run again.
- Add constraints to large tables as `NOT VALID`, then `VALIDATE CONSTRAINT` in a
  later file.

## Compatibility: expand, then contract

Migrations run while the old application version is still serving. So every
migration must work with the previous version.

1. **Expand.** Add tables, nullable columns or columns with a default. Add new
   enum values.
2. Deploy code that writes both shapes, then backfill.
3. **Contract.** In a later release, drop what no code reads.

Never rename or retype a column in place.

## Deployment

- The image carries `dbmate` and `src/migrations/`. The migration and the app use
  the same image SHA.
- Migrations are a gate. They run first, and the new version is deployed only if
  they succeed. A failed migration leaves the old version serving.
- One deploy per environment at a time.
- Re-running is safe: dbmate records what has run.
- Do not roll the schema back because a deploy failed. Fix forward. The `down`
  blocks are for development.
- The runner needs network access to the database in its private subnet.
- Suggested: a Terraform-managed job that the deployment depends on, in one
  `tf apply`. The infrastructure code is outside this repository's scope for
  now.

## Schema conventions

- Table and column names are `snake_case`. Tables are singular. The User table is
  `app_user`, because `user` is reserved _(assumed)_.
- `id uuid PRIMARY KEY DEFAULT gen_random_uuid()`.
- `created_at timestamptz NOT NULL DEFAULT now()`. Add `updated_at`, with the
  `set_updated_at()` trigger, unless the table is append-only.
- Enums are `text` with a `CHECK` constraint, so adding a value is an ordinary
  migration _(assumed)_.
- Always `timestamptz`. The database time zone is `Asia/Kolkata`.
- Index every foreign key that is searched or joined on.
- Foreign keys do not cascade on delete, unless the data model says the child is
  erased with the parent _(assumed)_.
- Rules the data model asks the database to enforce are constraints or triggers.
  Other rules stay in the application.
- Triggers raise with SQLSTATE `23514` (check violation) and a stable message.

## Roles

- Migrations run as the owner of the schema.
- The application connects as a member of `commons_app` _(assumed)_. It gets
  `SELECT`, `INSERT`, `UPDATE`, `DELETE` by default. Append-only tables revoke
  `UPDATE` and `DELETE`.
- Login users and passwords are made by the infrastructure code, not by
  migrations.
- Removing old audit events is an owner task. See Retention and cleanup.

## Retention and cleanup

Periodic work runs as separate worker tasks, on schedules managed by Terraform
_(decided 2026-12-15)_. The Terraform itself is outside this repository. This
covers the hourly task below and the data archival service.

The hourly task runs:

```sql
SELECT cleanup_expired();
SELECT audit_event_ensure_partitions();
```

`cleanup_expired()` deletes expired idempotency keys, and finished jobs and
uploads older than 30 days. `audit_event_ensure_partitions()` keeps twelve
months of partitions ahead.

The hourly task also refreshes `is_minor`, by updating the rows of minors who
have turned 18 (audit finding C-20). Without it they stay blocked from
enrolling.

Audit events are kept for at least one year _(assumed; legal to confirm)_.
After that the owner archives the oldest month to the log store, then runs
`DROP TABLE audit_event_YYYY_MM`. The application cannot do either.

Rows in `audit_event_default` mean the task stopped for a year. The owner has
to move them before that month's partition can be made.

The schema dump lists the partitions that exist on the day it is made, so
their names change over time.

Personal data is kept longer, possibly for good, in `pii_archive` (data model)
_(decided 2026-12-15; legal advice later)_. A separate data archival service
fills it. `cleanup_expired()` never touches it.

## Reference data

- Roles and platform settings that the platform needs to start are seeded by a
  migration, with `ON CONFLICT DO NOTHING`.
- Values that belong to one deployment (email pattern, repository URL, consent
  notices) are not seeded.

## First platform admin

`src/bootstrap/platform_admin.sql` is the entry point for Terraform at
deployment. Run it after `dbmate up`:

```sh
psql "$DATABASE_URL" -v oidc_subject=... -v email=... \
  -f src/bootstrap/platform_admin.sql
```

It creates the User and the `platform_admin` grant only if no active
`platform_admin` exists. So a redeploy changes nothing, and does not bring back
a grant that was ended while another admin exists. `oidc_subject` is the
subject the identity broker issues for that person.

## Checking a change

```sh
src/migrations/tests/run.sh
```

It starts a throwaway PostgreSQL, applies every migration, rolls all of them
back, applies them again, and runs the constraint checks. It needs `initdb`,
`pg_ctl`, `psql` and `dbmate` on `PATH`.
