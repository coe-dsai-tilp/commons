# Forum migrations

How the forum database is built. It follows
[conduct-migrations.md](../conduct-migrations.md). This page lists only what is
different or new. The SQL is in [src/forum/migrations/](../../src/forum/migrations/) and the dump
is [src/forum/schema.sql](../../src/forum/schema.sql). The forum code lives in
`src/forum/` (`migrations/`, and later `api/` and `ui/`). The docs stay in
`docs/forum/`.

## Same as Core

- dbmate, plain SQL, `YYYYMMDDHHMMSS_name.sql`, with `migrate:up` and
  `migrate:down`. One concern per file.
- `SET LOCAL lock_timeout = '5s'` first in every block.
- Time zone `Asia/Kolkata`, `timestamptz` everywhere.
- `snake_case`, singular table names, `uuid` keys with `gen_random_uuid()`,
  enums as `text` with `CHECK`, triggers raise `23514`.
- Expand, then contract. Fix forward in production.

## Different

| Point | Forum |
|-------|-------|
| Database | Its own database, `DATABASE_URL` of its own. No table is shared with Core |
| Roles | `forum_app` for the API, `forum_worker` for the worker. Both `NOLOGIN` groups. Login users come from the infrastructure code |
| Foreign keys to Core | None. Core ids are plain `uuid` columns |
| Deletes | Neither role holds `DELETE` on any table. `forum_cleanup_expired()` deletes, as the owner |
| RLS | On six tables. See [data-model.md](data-model.md) |
| Image and gate | The forum has its own image and its own migration gate, run first, as for Core |
| Bootstrap | None. The five types are seeded by a migration |

## The files

| File (in `src/forum/migrations/`) | Content |
|------|---------|
| `20261216000000_baseline` | Time zone, the two roles, `set_updated_at`, `forbid_change`, and the context helpers `forum_uid()`, `forum_has()` and `forum_is_worker()` |
| `20261216000100_types` | `thread_type` and the five seeded types |
| `20261216000200_forum_user` | `forum_user` |
| `20261216000300_thread` | `thread`, `reply`, `attachment`, `thread_event`, `outbox`, indexes, and the triggers for references, deadlines, per-type rules, history and the outbox |
| `20261216000400_rls` | The four rule functions, RLS on, and every policy |
| `20261216000500_cleanup` | `forum_cleanup_expired()` and `forum_anonymise_user()` |

## What the application does in every request

```sql
BEGIN;
SELECT set_config('forum.user_id', $1, true),
       set_config('forum.grants',  $2, true);
-- the request's queries, as forum_app
COMMIT;
```

`$2` is the grant list that Core returned for this caller (api.md, "What the
forum needs from Core"). A request that skips this sees nothing. The worker
connects as a member of `forum_worker` and sets neither.

## Hourly task

With the Core tasks, on the same Terraform-managed schedule:

```sql
SELECT forum_cleanup_expired();
```

The worker also sends the outbox: Notices to Core, and file purges to the
store. It marks each row `sent_at` when done.

## Checking a change

```sh
src/forum/migrations/tests/run.sh
```

It starts a throwaway PostgreSQL, applies every migration, rolls all of them
back, checks that no table or function is left, applies them again, and runs
`tests/rls.sql`. It needs `initdb`, `pg_ctl`, `psql` and `dbmate` on `PATH`.
To refresh the dump, set `SCHEMA_FILE=$PWD/src/forum/schema.sql`.

`tests/rls.sql` acts as nine people (two learners of one Run, a learner of
another, a forum moderator, an author, a course moderator, a grievance officer,
a platform admin, and a moderator of another Run). It checks that each sees
only what the table in [data-model.md](data-model.md) allows, that a private
thread, a hidden thread, an internal reply, an attachment, a history row and a
note do not leak, that writes the roles may not make are refused, that a
resolution is required, that the app role owns nothing and cannot bypass RLS,
and that cleanup and erasure work.

**Not checked:** concurrent writers, the performance of the policies on large
tables, and the application's own code, which does not exist yet.
