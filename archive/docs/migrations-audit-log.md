# Migrations audit: pgdb (search layer)

Created 2026-12-21. Audit of `/home/bvraghav/src/tilp/pgdb`, branch `develop`,
HEAD `113d74c`, against the authority in `commons` (`8ee6ee8` and later; the
Core migrations have not changed between them).

## Scope and method

- Two read-only passes: (1) execution and correctness of the three search
  migrations, the checks and `schema.sql`; (2) docs, conduct and the boundary
  with Core.
- Files: `src/migrations/20261221015000_search_index.sql`,
  `20261221015100_search_chunks.sql`, `20261221015200_search_access.sql`,
  `tests/run.sh`, `tests/search.sql`, `src/schema.sql`, and the docs.
- **The checks did not run.** `COMMONS_DIR=.../commons sh src/migrations/tests/run.sh`
  failed on the second migration with `extension "vector" is not available
  (0A000)`. This host has PostgreSQL 18.7 and no pgvector. Core and the first
  migration applied. Everything below the first migration comes from reading
  the code. The claim "checks pass" in `STATE_SUMMARY.md` is not reproduced.
- Counts: 1 high, 9 medium, 12 low. IDs M1 to M22.

## How to leave remarks

Write under `> BVR:` or `> BVR decision:` below a finding. I answer with
`> CLAUDE:`. Find open remarks with
`grep -n '^> BVR' archive/docs/migrations-audit-log.md`.

## High

### M1. pgdb shares the Core database, against the service rule

`README.md:7-11`, `HANDOVER.md:43-47`. `20261221015000_search_index.sql:31` has
`REFERENCES run (id)`, and `search_access.sql` reads `app_user`, `role_grant`,
`role` and `run` directly. Commons says each service owns its data, no service
reads another's tables, and Core ids are plain values with no foreign key. The
forum has its own database (`docs/services-split.md:70-74`).

What fits: Workers use Core's database as a separate deployment
(`services-split.md:21,44`), and Core stays the authority for permissions.
`services-split.md:104` already notes that a split search needs the allowed ids
passed in, and that this is poor for broad grants.

Commons gives no decision for content search. This needs a decision, because it
drives the foreign key, `search_has_permission` and the pinned Core ref.

## Medium

### M2. The access guarantee is not enforced in the database

`20261221015200_search_access.sql:2-3` says the check is here "so no caller can
widen it". `p_user` is caller supplied. The functions are not `SECURITY
DEFINER` and have no `GRANT` or `REVOKE`, so EXECUTE defaults to PUBLIC.
`commons_app` already has SELECT on every table through Core's default
privileges (`20261211000000_baseline.sql:15-17`), so it can read
`search_chunk.chunk_text` directly and skip the filter and the 200-character
snippet cap. Scenario: an API bug or injection running as `commons_app` reads
all chunks. Fix: a dedicated role, a REVOKE of SELECT on chunk text from
`commons_app`, and `SECURITY DEFINER` with a pinned `search_path`. Otherwise
reword the claim.

### M3. `search_has_permission()` reimplements the Core permission model

`search_access.sql:14-28` (and `:188-205`) join `app_user`, `role_grant` and
`role.permissions`, and use scope types `platform|run|course|org`, `valid_from`
and `valid_to` and `app_user.status='active'`. It does not handle
`erasure_pending`. Commons designs `access_check(user, permission, scope_chain)`
(`services-split.md:14`, `api-internal.md:75`) and the API repo carries a
stop-gap for it (see the combined audit below). Nothing enforces that the
stand-in equals it.

### M4. Core names are hard-coded

`search_access.sql:39-52` and `search_index.sql:14-16` read `access_audience`,
`access_mode`, `current_rev`, `revisions[].rev_no` and `item_ids` of `run`
(Core `20261211000200_catalogue.sql:39-46`). `:50` hard-codes the statuses
`'draft','submitted','suspended'` (Core CHECK at `catalogue.sql:41-43`). A Core
rename breaks pgdb silently, and the test only catches it on a re-pin.

### M5. Permission strings are hard-coded

`content.read_enrolled`, `content.read`, `preview.read`, `run.write`,
`run.approve`, `run.takedown` (`search_access.sql:41-52`). They match Core's
seed (`20261211000600_seed_roles.sql:8-14`) and `api.md` flow 3. Nothing
enforces it.

### M6. The decision table of api.md is copied

`search_access.sql:64-80` encodes rows 1 to 13 of `api.md:1357-1371`. Checked
row by row: it matches today, including the staff override and the not-started
rows. It will diverge silently if the table changes. Rows 12 and 13 collapse to
`false`, which is right for search.

### M7. `run.meta.language` is not defined in commons

`docs/data-model.md:129-130` of pgdb cites it as Core's. `search_chunk.ts_config`
defaults to `'english'` (`search_chunks.sql:53`). No commons doc mentions
`run.meta.language`.

### M8. `down` drops a shared extension

`20261221015100_search_chunks.sql:176` runs `DROP EXTENSION vector`. It fails,
or breaks other users, if anything else uses vector. The `up` installs it
(`:96`), so the migration role must be allowed to create it
(`docs/conduct-migrations.md:13`). Neither Core nor its baseline installs it.

### M9. Keyword search cannot use the GIN index

`search_access.sql:297` compares `c.tsv @@ websearch_to_tsquery(c.ts_config,
p_query)`. The query depends on the row's own `ts_config`, so it is not a
constant and `search_chunk_tsv_idx` (`search_chunks.sql:162`) cannot serve it.
Each query scans all eligible chunks. Reasoned from the query shape. No
EXPLAIN was run, because pgvector is missing. Fix: a query per language, or a
`WHERE ts_config = ...` split.

### M10. The tests do not cover the risky cases

`tests/search.sql` (not executed here, assessed by reading) asserts real
outcomes for five users (anonymous, auditor, learner, author, suspended), old
revisions, suspend and unsuspend, unfinished index, the model filter, the
snippet cap and many constraint refusals. Missing:

- the `run.takedown`-only holder (platform_admin, org_admin) on a suspended Run
  (`:228`); rows 8, 9, 11 and 12;
- expired or future-dated grants, course or org scope grants, and
  `erasure_pending` or `erased` Users;
- a teaser in a draft or suspended Run (the leak case) and `queued` or `failed`
  index statuses;
- a non-English `ts_config`, and any check on who may execute the functions.

`refused()` (`:11`) accepts any `integrity_constraint_violation`, so a refusal
can pass for the wrong reason, for example FK 23503 instead of the intended
check.

## Low

- **M11.** Vector recall under filtering. `SET hnsw.iterative_scan =
  'relaxed_order'` is on the function (`search_access.sql:267`). The access
  filter is a post-filter `IN (subselect)`, so a user who can read little can
  get fewer than `p_limit` rows, bounded by `hnsw.max_scan_tuples`. A function
  with a SET clause is not inlined. Not measured.
- **M12.** `search_run_access` runs up to six permission EXISTS checks per Run
  (`:217-228`). HANDOVER already notes a cache for later.
- **M13.** `search_item.hidden`, `starts_at` and `teaser` are copied once, on
  the ground that a revision never changes (`search_index.sql:56-57`), but there
  is no `forbid_change` trigger on `search_item`. An UPDATE can flip `hidden`
  silently.
- **M14.** Re-index gap. When a Run appends a revision and `current_rev` moves,
  the Run has no searchable items until the new `search_index` succeeds.
  Learners get nothing meanwhile. A design choice, close to HANDOVER decision 4.
- **M15.** `down` drops tables that hold data. Fine for dev rollback only.
- **M16.** `search_chunk (run_id, rev_no)` has no index. Harmless today.
- **M17.** The vector column is fixed at 1024 dimensions, with HNSW cosine ops.
  A dimension change needs a rewrite (HANDOVER decision 3).
- **M18.** `docs/conduct.md:10-11` is stale. It says the schema does not set
  the time zone and points to HANDOVER, which has no such item. Core sets it
  (`baseline.sql:9`) and `conduct-migrations.md:84` says so.
- **M19.** `search_chunks.sql:80` revokes UPDATE on `search_chunk` from
  `commons_app`, following the append-only rule (commons
  `docs/conduct-migrations.md:94-95`). The pgdb docs do not say so.
- **M20.** `docs/data-model.md:9` does not list columns. Commons lists them in
  the doc. pgdb points to the migrations.
- **M21.** `docs/data-model.md:201-203` says old revisions "stay searchable by
  nobody", while `HANDOVER.md:48` lists it as an open decision.
- **M22.** `README.md:44` runs `dbmate -d ... -d ...` with two directories.
  Multi-`-d` support was not checked here, and `conduct-migrations.md:25-27`
  relies on it too. The two `item_id` format and manifest-flag copies
  (`data-model.md:108`, commons `data-model.md:430,471-477`) were not checked.

## Checked and clean

- Filenames are `YYYYMMDDHHMMSS_name.sql` and sort after Core's last
  (`20261211000700`). Each file has `migrate:up` and `migrate:down`, and each
  block opens with `SET LOCAL lock_timeout='5s'`.
- Ids are `uuid` with `gen_random_uuid()`. Names are singular snake_case. `meta`
  has a GIN index. Enums are text plus CHECK. `set_updated_at()` and
  `forbid_change()` are reused from Core.
- The down order is right (chunk, unit, item, index, function). Cascades are
  limited to derived data, with comments. The `run_id` foreign keys do not
  cascade.
- Composite FKs with `UNIQUE (id, run_id, rev_no)` tie index, item and unit to
  one Run revision. `search_revision_guard` is safe because Core's
  `run_revisions_guard` makes `revisions` append-only
  (`20261211000500_revision_integrity.sql:19-26`).
- No leak found in the access SQL: hidden, draft, suspended and old-revision
  items are excluded, and a suspended User counts as anonymous. The run
  visibility rule matches `api.md:1344`.
- Style: no em dashes, en dashes or emojis in pgdb docs or SQL. `_(assumed)_`
  is used.
- `schema.sql` lists all three versions (`:3831-3833`) and holds the
  constraints, triggers, hnsw index and function bodies. Not regenerated, so not
  verified byte for byte.
- The README and `STATE_SUMMARY.md` counts match: 3 migrations, 4 tables, a
  `schema.sql` that includes Core, and a `run.sh` that applies, rolls back,
  re-applies and runs the checks.

## HANDOVER lists against commons

- **Needed from commons, all real:** `access_check()` (designed, not in a Core
  migration); a `search.index` Job kind (CHECK at `content.sql:71-72`, 11 kinds
  in `data-model.md:661`, none for search); audit actions (CHECK at
  `ops.sql:11`); a way to hide one item at once (revisions are append-only).
- **Open decisions:** (1) whether search is in the platform. Real. The only
  commons search is `POST /courses/search` over title and summary
  (`api.md:285`). (2) Shared or own database. See M1. (3) The embedding model
  and (4) old revisions are not covered by commons.

## Status and suggested order

Nothing decided yet. A suggested order:

1. Decision: M1 (shared or own database), then HANDOVER decision 1.
2. Make the checks run: install pgvector on a test host, run `run.sh`, and
   record the result. Until then treat "checks pass" as unverified.
3. Fix with no decision needed: M8, M2, M13, M10, M9.
4. Docs: M18, M19, M20, M21.
5. Ask of commons (docs first): `access_check()` migration, the `search.index`
   Job kind, audit actions, and a single-item hide.
