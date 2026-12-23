# What this closes from the review

The deep review of `coe-dsai-tilp/commons` found five things the design assumes
Terraform does and nobody had written, plus a set of findings that are
infrastructure-shaped. This is the honest mapping: what is closed here, what is
closed elsewhere, and what is still open.

## The five the review named

### 1. The monthly job that creates the next audit partition

**Was:** `audit_event_ensure_partitions()` exists and is tested, but nothing
calls it. Without it, every event after month twelve lands in
`audit_event_default` and retention stops working.

**Now:** `modules/maintenance` runs `SELECT audit_event_ensure_partitions(12);`
hourly, through an SSM document invoked by EventBridge Scheduler
(`schedules.tf`). It also checks `audit_event_default` and logs a warning when
it finds rows there, which is the signal that a partition was missed.

**Why hourly and not monthly:** the design's own text says the hourly task runs
this function. Twelve months of headroom refreshed every hour cannot fall a
year behind. See decision D14.

### 2. The hourly job that calls `cleanup_expired()`

**Was:** written, tested, never invoked, so idempotency keys and finished jobs
accumulate.

**Now:** the same document and schedule. It runs `cleanup_expired()`, the
`is_minor` refresh for learners who have turned eighteen, and the forum's
`forum_cleanup_expired()` on the forum database.

**A correction to the design, forced by the rbac work:** this job cannot run as
a runtime role. `cleanup_expired()` deletes, and the `is_minor` refresh updates
`app_user`; under the roles `coe-dsai-tilp/rbac` creates, neither
`commons_app` nor `commons_worker` may do those things. The job connects as
`commons_migrator`. Decision D12, and the rbac-side fix in
`docs/rbac-consistency.md`.

### 3. The migration gate runner

**Was:** the design describes the gate (migrations first, deploy only if they
succeed), says the first migration needs schema ownership, and notes no runner
exists.

**Now:** `modules/maintenance/scripts/migrate.sh`, as an SSM document run on the
worker. Five stages, each idempotent:

1. master bootstrap: create `commons_migrator`, the four group roles, the forum
   database, and hand `public` to the migrator
2. service logins: `commons_api`, `commons_worker_login`, `forum_api`,
   `forum_worker_login`, each inside its group
3. `dbmate up` as `commons_migrator`, in the application image, so the
   migrations and the code are the same build
4. the first platform admin, from `src/bootstrap/platform_admin.sql`, only when
   no active admin exists
5. a read-only verification that raises, and so fails the gate, if any role is
   wrong

Passwords never reach a command line: the SQL reads them from the environment
with psql's `\getenv`, and the environment is filled from Secrets Manager at run
time.

**Still open:** nothing calls the gate automatically. There is no deploy
pipeline yet. The document is the missing runner; wiring it into a deployment
is the next piece of work.

### 4. S3 lifecycle rules and incomplete multipart uploads

**Was:** an assumption. Parts billed forever.

**Now:** every bucket aborts incomplete multipart uploads after 7 days
(`modules/storage/main.tf`). The uploads bucket also expires objects after 30
days, matching the 30-day retention on the `upload` table, and keeps noncurrent
versions for 7. Content and forum keep noncurrent versions for 30 days. The
archive bucket transitions to Glacier Instant Retrieval at 90 days and expires
at seven years.

### 5. Backups and point-in-time recovery, with numbers

**Was:** "proposed", with no RPO or RTO written down.

**Now:** `backup_retention_period = 7`, `copy_tags_to_snapshot`, a final
snapshot on delete, deletion protection on, and both the storage and the
snapshots encrypted with a customer-managed key. RPO and RTO are written down
in decision D9: RPO five minutes, RTO about an hour for the pilot, both to be
tested with a real restore before anyone relies on them.

**And the second path, added 2026-12-24:** the dump rotation in D10a is built in
`modules/backup`. A timer on the worker dumps, encrypts, uploads and prunes; the
worker's grant is scoped to the dump prefix; the archive lifecycle rules are
filtered so nothing expires the six-monthly copies; and one `BackupAgeSeconds`
alarm covers a timer that stopped. The restore drill and the Deep Archive gap
are in `docs/backup-restore.md`. The drill has not been run against a live
database yet, so the dump path's RTO is a target too.

## Infrastructure-shaped findings beyond the five

| Finding | State |
|---|---|
| One database role for both the API and the workers | Closed in rbac. Terraform provisions the matching logins and the migrator, one secret each (`modules/database/secrets.tf`) |
| No network logging | Closed: VPC flow logs, all traffic, one year in CloudWatch (`modules/network`) |
| No S3 access logging | Closed: the `uploads`, `content` and `forum` buckets log server access to the `access-logs` bucket, which is SSE-S3 because AWS requires that of an access-log destination (X14) |
| Buckets reachable from anywhere with valid credentials | Closed for the four data buckets: object access requires the VPC endpoint and TLS. The two log buckets have to accept a writer from outside the VPC, so their policies admit one service each instead |
| No alarms | Closed as far as the topic: `modules/alerts` creates the SNS topic every alarm publishes to, and `alarm_actions` defaults to it. An email subscription is optional (`alert_email`), so with that empty the topic exists and nobody is subscribed to it |
| No readiness endpoint | Not infrastructure. The application serves it |
| No cache headers on per-caller responses | Not infrastructure. API headers plus edge cache rules |
| No rate limits with numbers | Cloudflare, not Terraform here. See decision D15 |
| No config reference | Not infrastructure |
| No CI | The tree has `infra/.github/workflows/validate.yml`, which GitHub never runs because it reads workflows only from the repository root. Left in place deliberately (X11, option 2). The rbac repository has its own |

## What is still missing before a first real deploy

In the order they would bite:

1. **An application image.** The tree makes a place for the API and the
   workers; it does not install them. The gate refuses to run without an image.
2. **A Cloudflare zone under code, or at least a written set of rules.** DNS,
   WAF, rate limits, cache rules, and the certificate at the origin.
3. **A deploy pipeline** that calls the gate and then replaces the image on the
   API and worker hosts.
4. **A restore drill.** The RTO in D9 is a target until someone runs it.
5. **Auto scaling, or a written acceptance of single-instance downtime.**
