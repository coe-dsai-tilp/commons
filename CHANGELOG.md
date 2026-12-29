# Changelog

Changes to the Terraform infrastructure in `infra/`. The rest of the repository
has no release yet. When another part gets one, add its entries under its own
version rather than editing these.

The format is [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the
versions are [Semantic Versioning](https://semver.org/spec/v2.0.0.html). The
version belongs to `infra/` alone; the repository as a whole does not share one.

## [Unreleased]

### Added

**Forum provisioning.** The forum host's role now reads `forum_worker` as well
as `forum_api`, because the forum worker runs there. A new `modules/platform`
creates the forum callback token as its own credential, and `platform.env` now
carries `APP_ENV=production`, `FORUM_URL`, `FORUM_ADDR`, the callback-token
secret name and the forum's S3 settings. The migration gate's forum stage ends
with `20_verify.sql`, which now checks the four forum roles and that no service
login sits inside another service's group, and its forum migrations come from
pgdb's `src/forum/migrations` rather than the stale copy in this repository.
`docs/deploy.md` records what the forum worker reads and which settings the
deploy still supplies. Decision D24.

## [0.1.0] - 2026-12-26

First release of the infrastructure tree. It is a **minor** release and not
1.0.0. The reasons are in "Why 0.1.0" below.

### Added

**Root configuration.** `providers.tf`, `versions.tf`, `main.tf`,
`variables.tf`, `locals.tf`, `outputs.tf` and `terraform.tfvars.example`.
Terraform 1.9 or later, AWS provider `~> 6.0`, random provider `~> 3.6`. The
backend is local on purpose: nothing has to exist before the first run.

**Eight modules.**

- `modules/alerts`: the SNS topic every alarm publishes to, with an optional
  email subscription.
- `modules/network`: VPC `10.20.0.0/16` across two AZs, two public subnets for
  the edge, two private subnets for the API, workers and forum, two isolated
  database subnets with no route to the internet, one NAT gateway, an S3 gateway
  endpoint associated with every route table including the public one, VPC flow
  logs to CloudWatch for a year, and one security group per role.
- `modules/storage`: six private buckets. `uploads`, `content`, `forum` and
  `archive` share one SSE-KMS key; `access-logs` and `logpush` are SSE-S3
  because the services that write them cannot use the key. Versioning, TLS-only
  policies, lifecycle rules, Glacier Instant Retrieval at 90 days for the two
  log buckets, seven years for the archive, and a seven-day abort on incomplete
  multipart uploads everywhere.
- `modules/database`: RDS PostgreSQL 16, `db.t4g.medium`, 100 GB gp3
  autoscaling to 500 GB, single-AZ, seven-day point-in-time recovery, a
  parameter group pinned to `Asia/Kolkata`, enhanced monitoring, Performance
  Insights, log exports into log groups the module creates with a year of
  retention, six Secrets Manager entries (RDS master, migrator, api, worker,
  forum_api, forum_worker), bootstrap and verification SQL, and alarms.
- `modules/queue`: one standard queue, a dead-letter queue, long polling, and
  alarms on depth and age.
- `modules/registry`: one ECR repository, `${name}/app`, immutable tags, scan on
  push, untagged layers expired after seven days, the last thirty tagged images
  kept.
- `modules/compute`: four Amazon Linux 2023 instances (edge, api, worker,
  forum), no key pair, no SSH, SSM only, IMDSv2 required, encrypted 30 GB gp3
  root volumes, an Elastic IP on the edge, one IAM role and instance profile per
  service, Docker installed and logged in to the registry at first boot, the
  CloudWatch agent configured at first boot, a Session Manager preferences
  document with its own log group, and an instance alarm per host.
- `modules/maintenance`: two SSM documents (the migration gate and the hourly
  maintenance task) and one EventBridge Scheduler schedule that invokes the
  maintenance document hourly.

**Logging.** One CloudWatch log group per stream, a year each:
`/<name>/edge/nginx-access`, `/<name>/edge/nginx-error`, `/<name>/<role>/app`
and `/<name>/<role>/cloud-init`, plus `/aws/ssm/<name>/sessions` for Session
Manager and the flow-log group. The agent configuration is rendered from the
same map that creates the groups.

**Documents.** `docs/decisions.md` (D1 to D23, every default the design left
open), `docs/deploy.md` (the runbook), `docs/review-findings.md`,
`docs/rbac-consistency.md`, `docs/updates/2026-12-23-pilot-run-findings.md`, and
`README.md`.

**Tooling.** `scripts/check.sh`, `.tflint.hcl` with the bundled rules only,
`.github/workflows/validate.yml` (left in `infra/`, where GitHub does not read
it; finding X11), and a root `.gitattributes` pinning `*.sh`, `*.sql` and
`*.tftpl` to LF.

**Audit answers.** `archive/docs/infra-audit-log.md` now carries answers for X1
to X12, X14, Q1 to Q5 and the registry half of Q7, with sir's remarks of
2026-12-21 and 2026-12-22 kept beside them.

### Changed

- `edge_allow_http` defaults to `false`. The certificate is issued by DNS-01, so
  the origin never needs port 80 (finding X4, question Q3, decision D16).
- Security groups had no egress rule at all. Egress is now explicit per group,
  and the three internal service connections sir approved on 2026-12-21 are
  open: forum to API on 8080, API to forum on 8081, worker to forum on 8081
  (finding X1, decision D19).
- Log destinations are split out of `archive`: `logpush` for Cloudflare
  (finding X3, decision D17) and `access-logs` for S3 server access logs
  (finding X14, decision D18).
- The API role lists content keys and no longer reads content objects (finding
  X8, decision D21).
- The parameter group uses `name_prefix`, so a change that replaces it no
  longer collides with the fixed name.
- RDS log exports land in log groups the tree creates with a year of retention,
  instead of groups RDS creates for itself that never expire.
- `10_runtime_logins.sql` sets a password only when the environment supplies
  one, so a core-only gate no longer resets the forum's logins to a value
  committed in this repository.
- The maintenance schedule targets the Scheduler universal target for
  `ssm:sendCommand` and carries the document name in its input, instead of
  pointing at the document ARN and calling nothing.
- The bootstrap grants each group role to `commons_migrator` `WITH ADMIN
  OPTION`, and makes it the owner of both databases.
- The gate and maintenance documents are built from LF content, and the master
  URL is built from the migrator secret's host and port rather than from the
  RDS-managed master secret, which holds only a username and a password.
- The compute module receives the gate's secrets and the registry URL, and the
  worker can read the secrets the gate needs.
- `check.sh` and the validation workflow both cover the registry module, so all
  eight modules are checked.
- Root outputs grew: `image_repository_url`, the six bucket names, the
  session-preferences document and its log group, and the retention settings.

### Fixed

Seven defects found in the review pass of 2026-12-22. Each one passed
`validate` and would have failed on the first real deploy or quietly broken
something after it:

1. The S3 gateway endpoint was not associated with the public route table, so
   the edge could not read the content bucket and every gated file would have
   returned 403.
2. The service roles held `kms:Decrypt` on the S3 key only, so every
   `GetSecretValue` for their RDS-encrypted secrets would have failed at
   start-up.
3. `10_runtime_logins.sql` set every password unconditionally, resetting the
   forum's logins to a literal committed in the repository.
4. The `postgresql` and `upgrade` log groups RDS creates for itself had no
   retention.
5. The parameter group could not be replaced.
6. The forum host had no instance alarm while the other three did.
7. The hourly maintenance schedule fired and called nothing.

Four defects found by the pilot run of 2026-12-23, in the order they stopped it:

1. The gate document shipped with CRLF line endings, so the script died with
   exit 127 before its first line. Fixed with `.gitattributes` and LF content.
2. The gate read host and port out of the master secret, which does not carry
   them.
3. Postgres 16 and later need `ADMIN OPTION` to hand out a role.
4. Nothing made the migration role the owner of the database, so `dbmate up`
   failed on the first migration.

Three gaps the same run hit: nothing installed Docker or logged the worker in
to the registry, the worker could not read the gate's secrets, and there is no
migrations image in the repository. The first two are fixed. The third is open;
see "Not in this release".

### Why 0.1.0

- The tree has been applied once, in the pilot of 2026-12-23, on a test
  account, and destroyed afterwards. The four defects that run found were fixed
  in the commits after it. **The tree as it stands has not been through another
  plan or apply**, so the fixes are reviewed and validated, not proven.
- There is no application image and no migrations image in the repository, so
  the migration gate cannot be run from the repository as it stands, and the
  instances come up empty. Nothing installs nginx on the edge.
- Decisions that block a first apply are still open: where the identity broker
  runs (Q6), archive object lock (Q11), who builds and pushes the image (the
  second half of Q7), who writes the nginx configuration (Q1), and who owns the
  Cloudflare zone (Q12).
- Single points of failure are accepted only by default, not by decision: one
  NAT gateway, one host per role, Multi-AZ off (Q8, Q9).
- The state backend is local. Two people applying this tree with local state
  will fight.

A 1.0.0 would claim a stack that comes up and serves. This one is a stack that
validates, that an audit has been through, and that one pilot has run parts of.

### Checks at this release

Run on 2026-12-26, Terraform 1.17.3, AWS provider 6.75.0, from `infra/`:

- `terraform fmt -check -recursive`: clean
- `terraform init -backend=false`: providers resolved, no AWS call
- `terraform validate`: valid
- module validate for all eight modules: valid
- `tflint`: not run for this release (not installed on the machine that ran the
  other checks). The last recorded tflint run is 2026-12-22, zero issues.

No plan and no apply were run for this release. A plan reads the account.

### Not in this release

- The application, its container image and a migrations image or Dockerfile.
- The nginx configuration for the edge.
- A deploy pipeline. The migration gate is an SSM document somebody runs.
- Cloudflare: DNS, WAF, rate limits, cache rules, Logpush role.
- The identity broker (Keycloak).
- The 3-2-1 log copy.
- Object lock on the archive bucket.
