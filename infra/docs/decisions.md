# Decisions this tree makes

The design leaves several things open. Each is settled here with a default, so
the tree is usable, marked so it can be argued with, and listed so nobody
discovers it at apply time.

Ordered by how much it costs to get wrong.

---

## D1. The database is RDS, not a server in the EC2 box

**Design says:** `architecture.md` draws a `DB Server` inside the EC2 group.
**This tree:** `aws_db_instance`, PostgreSQL 16.

**Why:** the review found backups and point-in-time recovery still marked
"proposed". On RDS, PITR is a setting. On a self-managed server it is a cron
job, a WAL archive, a restore script and someone on call. The design also needs
a second database for the forum, which RDS gives in one instance.

**Cost of being wrong:** if the platform must run on a server we control (a
data-residency argument, or a hosting contract), this is the largest rewrite in
the tree: the database module, the subnet group, the secrets and the gate all
change.

**Change it:** replace `modules/database` with an EC2 instance plus a backup
path, and keep the secrets and the bootstrap SQL as they are.

---

## D2. One RDS instance, two databases

**Design says:** the forum has its own database and its own deployment, with no
shared tables.
**This tree:** `commons` and `forum` on one instance, separate databases,
separate roles, separate hosts.

**Why:** the isolation the design asks for is at the database and role level,
and that is kept. A second instance doubles the fixed cost of the pilot for
isolation the forum's own RLS and role split already give.

**Change it when:** the forum's load or its data sensitivity justifies its own
instance. Then it is a second `aws_db_instance` in the same module, a second
set of secrets, and a different secret on the forum host.

---

## D3. Compute is EC2, one host per service

**Design says:** EC2 with a reverse proxy in front of an API server.
**This tree:** four instances: edge, api, worker, forum.

**Why:** the design is explicit about the shape, and a container orchestrator
adds a control plane to operate and pay for before there is a deploy pipeline.
The hosts are cattle anyway: no key pair, no SSH, everything through SSM, and a
rebuild is a `terraform apply`.

**Not decided:** auto scaling. With one instance per role there is a single
point of failure in each. Before real learners, either put the API behind an
Auto Scaling group with a target group, or accept the downtime. The tree does
not choose for you.

---

## D4. The edge is one instance serving three names

**Design says:** a reverse proxy in front of the API, and a separate content
host for gated files.
**This tree:** one edge instance, three virtual hosts: API, content, forum.

**Why:** the content host asks the API whether a file may be served and then
streams it from S3. That is a location block, not a service. Splitting it later
is an `aws_instance` and a DNS record.

**Change it when:** the content path needs its own scaling, which is the moment
it carries more traffic than the API.

---

## D5. The public prefix is served by the origin, not by Cloudflare reading S3

**Design says:** a worker copies public content to
`public/runs/<run_id>/<rev_no>/`, and Cloudflare reads that prefix from S3
through an authenticated origin.
**This tree:** the edge serves the public prefix from the private bucket and
Cloudflare caches it.

**Why:** Cloudflare cannot authenticate to a private S3 bucket without either a
public bucket (which the design forbids) or a Worker signing requests (which the
design also forbids, to keep the edge swappable). The consistent path is the
origin serving the bytes and the edge caching them. Cache hit ratio does most of
what the direct path was meant to do.

**Cost of being wrong:** none in correctness; a little more origin traffic.

**Accepted 2026-12-21** by the design owner, as option 1 of finding X7 in
`archive/docs/infra-audit-log.md`. The diagram in `docs/architecture.md` stays
as the design intent, per X10.

**Change it when:** the edge provider offers private origin authentication that
is portable, or the public prefix gets enough traffic to justify a second
origin.

---

## D6. One NAT gateway

**Default:** `single_nat_gateway = true`.

**Why:** a NAT gateway per AZ is the standard answer for an AZ failure, and it
is also a fixed hourly charge per AZ. For a pilot, one is enough.

**Change it before anything real:** set it to `false`. With one NAT, an AZ
failure takes every private host's outbound traffic with it, including SSM, so
the hosts become unreachable exactly when you need them.

---

## D7. Interface endpoints are off

**Default:** `enable_interface_endpoints = false`.

**Why:** SSM, Secrets Manager and CloudWatch Logs endpoints cost a fixed hourly
charge per endpoint per AZ. With NAT in place they buy nothing at pilot scale.
Set it to `true` to take NAT out of the path for those services, which is also
how to run with no NAT at all.

---

## D8. Sizing

| Item | Default | Note |
|---|---|---|
| Edge | `t4g.small` | Terminates TLS and streams files |
| API | `t4g.small` | Burstable |
| Worker | `t4g.medium` | Unzips and hashes bundles; the heaviest job |
| Forum | `t4g.small` | |
| Database | `db.t4g.medium`, 100 GB gp3, autoscaling to 500 GB | |
| Multi-AZ | off | |

**Nothing here is measured.** These are the smallest sizes that are not
embarrassing. The design itself says no load was measured, so treat the first
month as a measurement, not a capacity plan. Watch the database CPU and
connection alarms; they are already in the tree.

**Multi-AZ off is a pilot decision.** An AZ failure is then an outage and a
restore, not a failover.

---

## D9. Backups: 7 days of PITR, and the numbers

**Default:** `db_backup_retention_days = 7`.

**What that gives:** restore to any second in the last seven days, on a new
instance. Final snapshot on delete. Snapshots encrypted with the RDS key.

**RPO and RTO, written down as the review asked:**

- **RPO: five minutes.** RDS archives WAL continuously; the exposure is the
  last few minutes of transactions, not a day.
- **RTO: about an hour for the pilot.** A restore creates a new instance and
  replays WAL. The variables are instance size and volume, not the tool. Add
  the time to repoint the API at the new endpoint, which today is editing one
  secret and restarting the service.

**These are targets, not guarantees.** Test them once with a real restore
before anyone puts them in a policy document. `docs/deploy.md` has the drill.

**If the database team moves to a self-hosted server**, this decision is not the
backup plan any more. Sir's position on X5 and X6 (2026-12-21) is the plan then:
encrypted dumps copied off host, one tested restore, health checks on backup age
and disk usage, and the rotation in D10a. RPO becomes the dump interval, which is
a written acceptance of losing up to a day, and PITR is what that path gives up.

**Raise it:** 35 days is the RDS maximum. It costs storage, not a new resource.

---

## D10. Archive retention: 7 years, placeholder

**Default:** `archive_expiry_days = 2555`, transition to Glacier Instant
Retrieval after 90 days.

**Why 7 years:** a guess at what a records policy will say, in the same way the
design guesses one year for audit events and marks it "legal to confirm".

**This is a legal question, not an engineering one.**

**Not done:** object lock. The archive bucket is versioned and lifecycle-managed
but not immutable. If a records requirement says the archive cannot be deleted
even by an administrator, that is `object_lock_enabled` on the bucket, and it
has to be decided before the first object is written.

---

## D10a. The dump rotation, if the database is self-hosted

**Source:** sir's remark on X6, 2026-12-21, adopted 2026-12-22. This is the
design for the case D1 does not cover: a PostgreSQL server we run.

| Tier | Kept | Copies |
|---|---|---|
| half-hourly | one day | 48 |
| three-hourly | one week | 49 |
| daily | one month earlier | 31 |
| weekly | one year earlier | 52 |
| six-monthly | beyond that | one per six months |

About 180 objects in Glacier Instant Retrieval, and the six-monthly copies in
Glacier Deep Archive. Compressed, timestamped dumps, pruned by least recent.

**Three conditions, not options:** the dump leaves the host (the archive
bucket), it is encrypted before it does (SSE-KMS covers the bucket, not the
file on the instance), and a health check covers backup age and disk usage.

**A systemd timer, not a cron job.** A cron job that fails does so silently. A
failed timer is in `systemctl --failed` and the journal.

**Not built.** Nothing in this tree takes a dump yet. The rotation above is what
the work implements if the database team chooses a server we run.

---

## D11. Every bucket is SSE-KMS with one key

**Default:** one customer-managed key for all four buckets, one for RDS.

**Why:** a customer-managed key is what lets access be revoked at the key
level, and the key policy is where the log-delivery service is allowed to
write. Bucket-key encryption is on, which keeps the KMS request cost flat.

**Not done:** a key per bucket or per data class. Worth it if the audit archive
must be readable by a different set of people than course content.

**Exception: the two log buckets are SSE-S3, not SSE-KMS.** S3 server access
logs require an SSE-S3 destination (X14) and Cloudflare Logpush cannot use a key
in this account (X3). The key policy therefore no longer carries a
log-delivery statement.

---

## D12. The hourly job runs as `commons_migrator`

**This one matters, and it follows from the rbac work.**

`docs/conduct-migrations.md` says the hourly task runs `cleanup_expired()`,
`audit_event_ensure_partitions()` and refreshes `is_minor`. Under the roles
`coe-dsai-tilp/rbac` now creates, neither runtime role can do all of that:

- `cleanup_expired()` deletes from `job`, `upload` and `idempotency_key`. The
  design deliberately takes `DELETE` away from the runtime roles.
- the `is_minor` refresh updates `app_user`. `commons_app` may update only its
  own row under RLS; `commons_worker` has no `UPDATE` on `app_user` at all.

So the maintenance document connects as `commons_migrator`, the owner, which
bypasses RLS and holds the deletes. That is the same choice the design already
makes for audit retention ("removing old audit events is an owner task").

**The cleaner fix, for the rbac repository rather than this one:** a
`SECURITY DEFINER` function `refresh_is_minor()` owned by the migrator and
granted to `commons_worker`, the way `audit_event_ensure_partitions()` is
already granted to `commons_app`. Then the job could run as a runtime role.
Recorded in `docs/rbac-consistency.md`.

---

## D13. The migration gate runs on the worker instance

**Design says:** migrations are a gate, run first, and the new version deploys
only if they succeed.
**This tree:** an SSM document, run on the worker, invoked by hand or by the
deploy pipeline.

**Why the worker:** it already has a route to the database, it already holds the
migrator secret, and it serves no traffic, so a failed gate does not take the
old version down with it.

**Not done:** wiring the gate into a deploy. The design says the deployment
depends on the gate; there is no deployment pipeline yet, so the dependency is a
documented step. When there is one, it calls
`aws ssm send-command --document-name <name>-migrate` and waits.

---

## D14. The monthly partition job is the hourly job

**The review listed a monthly job that creates the next audit partition as
missing.** The design's own text says the hourly task runs
`audit_event_ensure_partitions()`, which keeps twelve months ahead.

**This tree** runs it hourly and adds no monthly schedule. A monthly job that
misses one execution leaves eleven months of headroom instead of twelve; the
hourly one cannot fall a year behind without twelve failures. Same work, fewer
moving parts.

---

## D15. No WAF, no rate limits, no certificate automation here

The review's findings about cache headers, rate limits and readiness are real.
None of them are Terraform in this shape:

- **Rate limits and WAF** belong to Cloudflare. Until the zone is under code
  they are dashboard settings. The origin lockdown in this tree is the AWS half.
- **Cache headers** are the API's response headers plus the edge's cache rules.
- **Readiness** is an endpoint the application serves.

Listed here so nobody reads "infrastructure done" as "these are done".

---

## D16. Port 80 is closed; the certificate is issued by DNS-01

**Was:** `edge_allow_http = true`, with port 80 open to `0.0.0.0/0` for ACME
http-01. The design's allowed-connections table lists 443 only (finding X4).

**Now:** `edge_allow_http = false`. The certificate is issued by DNS-01, so the
CA never needs to reach the origin on port 80, and Cloudflare answers the HTTP
to HTTPS redirect at the edge. Q3 and X4 are the same decision and this settles
both.

**Cost of being wrong:** DNS-01 needs an API token for the DNS zone on the host
or in a job, which is one more secret to hold and rotate. http-01 needs no
secret but needs port 80 open to the whole internet, which is the hole the
design says is not there.

**Reversing it:** set `edge_allow_http = true` and use http-01. That opens 80 to
everyone, not only to Cloudflare's ranges.

---

## D17. Cloudflare Logpush writes to its own bucket

**Was:** Logpush was expected to write edge logs into `archive`, whose policy
refuses object writes from anywhere except the S3 VPC endpoint. Logpush writes
from Cloudflare's network, so it could not (finding X3, option 1).

**Now:** a `logpush` bucket, SSE-S3, private, TLS only, versioned, with the
archive's lifecycle (Glacier Instant Retrieval at 90 days, expiry at seven
years). Its policy admits exactly one writer: the IAM role Cloudflare assumes,
supplied as `logpush_role_arns`. Empty by default, which means the bucket takes
no writes until someone creates that role in Cloudflare's Logpush setup for this
bucket and pastes its ARN in.

**Why not an exception on `archive`:** one bucket with two writers and two
policies is how a bucket ends up accepting writes from the wrong service. Two
buckets, two purposes, two policies.

---

## D18. S3 server access logs get their own SSE-S3 bucket

**Was:** the `uploads`, `content` and `forum` buckets logged server access into
`archive`, which is SSE-KMS. AWS documents that the destination bucket for
server access logs must default to SSE-S3; with SSE-KMS, delivery can fail or
arrive encrypted with a key the service cannot use (finding X14, option 1).

**Now:** an `access-logs` bucket, SSE-S3, private, TLS only, object access
refused outside the VPC endpoint except for the log delivery service, with the
archive's lifecycle. All three buckets log there. `archive` keeps SSE-KMS and
keeps the log-delivery exception out of the key policy, because nothing writes
logs to it any more.

**Not done:** alarms on the log buckets' size or on delivery stopping. Nothing
tells us today if access logging quietly stops.

---

## D19. Egress is explicit per security group

**Was:** no security group had an egress rule at all. A security group the AWS
provider creates has no default allow-all egress, so no instance could open a
connection: not to the API, the database, SSM, S3 or Secrets Manager (finding
X1, the blocking one).

**Now:** per group, and nothing else: the edge to the API on 8080 and the forum
on 8081; api, worker and forum to the database group on 5432; 443 to the S3
managed prefix list; 443 to the internet through the NAT for SSM, Secrets
Manager, SQS, CloudWatch, KMS, the identity broker, the CA and package updates;
DNS to the VPC resolver.

**Status: implemented, not yet approved.** X1 had no decision line in the audit
log. This is its recommended option, the one that keeps the design's "anything
not listed is denied" rule; the alternative is allow-all egress on each group,
which gives that rule up.

**The three internal connections are open (2026-12-22).** Sir answered X1 on
2026-12-21: the two connections recorded here as not opened do need opening.
`docs/architecture.md` still does not draw them, so they are recorded here:

| From | To | Port | Why |
|---|---|---|---|
| forum | api | 8080 | `docs/api-internal.md` section 1: permissions, run scope, user lookup, notices |
| api | forum | 8081 | section 5: the staff note when a Run is rejected |
| worker | forum | 8081 | section 5: the erasure, which runs on the worker with the `user.erasure` job |

Each is a rule on both sides, egress on the caller and ingress on the callee.
The API now accepts 8080 from two groups, the edge and the forum, and the forum
accepts 8081 from two, the edge and the API, plus the worker. Nothing else was
widened.

---

## D20. Every SSM session is logged to CloudWatch

**Was:** the compute module's own comment said the session is audited, and
nothing configured the audit. Session Manager records commands only when a
preferences document names a destination (finding X9, option 1).

**Now:** an `aws_ssm_document` of type Session, `${name}-session-preferences`,
streaming to the log group `/aws/ssm/${name}/sessions`, kept a year like the
flow logs. Administrators start sessions with
`--document-name <name>-session-preferences`; without it the AWS-managed
default is used and nothing is logged.

**No instance permission was added:** the SSM service writes the log, not the
instance. The instance role already has `AmazonSSMManagedInstanceCore`.

**Not done:** the log group is not encrypted with a customer-managed key, which
would need a key policy for the SSM service. CloudWatch's own encryption covers
it at rest.

---

## D21. The API lists content keys and cannot read content

**Was:** the API role's content statement granted `s3:GetObject` on the whole
`content` bucket, contradicting the comment beside it and the design line that
the API returns the S3 key and never reads the bytes (finding X8).

**Now:** `s3:ListBucket` on the bucket only. Checked against
`docs/architecture.md` (the gated-file row) and `docs/api-internal.md`, which
gives the API no content read: the edge asks the API whether a file may be
served and streams it itself.

**If the API turns out to need an existence check:** a `HeadObject` needs
`s3:GetObject`, so grant it on the one prefix the check uses, not on the bucket.

---

## D22. Application and proxy logs go to CloudWatch, one group per stream

**Was:** the CloudWatch agent policy was attached to every role and no agent
configuration existed, so nginx, application and cloud-init logs never left the
host. Q5 in `archive/docs/infra-audit-log.md`.

**Now:** `modules/compute` creates the log groups and writes the agent
configuration at first boot. A year of retention each, per stream, so one noisy
stream cannot shorten another's retention:

| Group | Written by |
|---|---|
| `/<name>/edge/nginx-access` | nginx, edge only |
| `/<name>/edge/nginx-error` | nginx, edge only |
| `/<name>/<role>/app` | the service, on all four hosts |
| `/<name>/<role>/cloud-init` | cloud-init, on all four hosts |

**The application's half of the contract:** it writes `/var/log/commons/app.log`,
created at boot. A service that logs only to stdout and the journal is not
collected yet.

**The agent failing must not fail the boot.** The install and the start are both
guarded: a host whose agent did not start keeps its logs on disk and stays
reachable over SSM.

**Not done:** the 3-2-1 copy (design decision 10), and rotation of the files
themselves. `cloud-init-output.log` is the one that grows fastest.

---

## D23. The image lives in one ECR repository

**Was:** `container_image` was a free string and no registry existed, so the
gate refused to run and nothing said where an image should come from. Q7.

**Now:** `modules/registry` creates `${name}/app`: private, immutable tags, scan
on push, untagged layers expired after seven days, the last thirty tagged images
kept. Every instance role can pull from it and do nothing else there.

**Why immutable tags:** a tag that can be moved means a redeploy can ship
different bytes under the name that was tested. The tag is the commit, so
`container_image` is `<repository-url>:<commit>`.

**Not done, and not Terraform:** the build and the push. That is the
application repository's pipeline, and until it exists the image is built and
pushed by hand. A deploy pipeline that replaces the running image is also still
missing; the gate is an SSM document somebody runs.

---

## D24. The forum is provisioned with its worker, its own callback credential, and a gate that checks it

**Was:** the forum host's role could read `forum_api` only, although the forum
worker runs on that host and reads `forum_worker`. `platform.env` carried no
forum settings at all: no URL for Core to call, no address for the forum to
listen on, no attachment store. The gate's forum stage created the forum logins
and then verified nothing, so a broken forum login passed the gate. And the gate
applied the forum migrations from the copy in this repository, which stops at
2026-12-16 while pgdb's real migrations continue from a 2026-12-27 baseline.

**Now:**

- **The forum host's role reads both forum secrets.** One instance runs the
  forum API (`forum_api`, port 8081) and the forum worker (`forum_worker`, no
  listener, erasure pool from the same login).
- **The callback token is its own credential, created by Terraform.** Core
  presents it on `POST /internal/notes` and the forum checks it. The forum's
  separate `FORUM_SERVICE_TOKEN` is what the forum presents to Core; one
  credential per calling service is `docs/api-internal.md` section 2. The forum
  falls back to the service token for inbound callbacks when this one is unset,
  with a warning, which is why the two are not the same value here.
- **`FORUM_URL` is the forum instance's private address, port 8081.**
  `platform.env` also sets `FORUM_ADDR=:8081` on the forum host, because the
  application's default is 8090 and a forum listening there answers nobody.
  There is no internal DNS name in this tree, so the address is the instance's
  private IP: replacing the forum host rewrites the API host's user data in
  place, and the new value takes effect at that host's next boot, not on the
  replacement. The API's user data is a local of its own for this reason: one
  map holding every host's user data would make each instance depend on the
  other and Terraform would refuse the cycle.
- **`APP_ENV=production` on every host.** The application refuses `DEV_AUTH`
  only in production, so a staging value accepts an unsigned dev token.
  Production also makes `CONTENT_TOKEN_SECRET` and `CURSOR_SECRET` mandatory,
  which `docs/deploy.md` section 6 lists as deploy-supplied.
- **The forum's attachment settings are written, its credential pair is not.**
  The service reads all five `FORUM_S3_*` settings together and refuses a
  partial set. The endpoint, bucket and region are configuration and are in
  `platform.env`; the access key pair is a credential and comes from the secret
  store at start, like a database login. A host without the pair does not start,
  which is the loud failure rather than a forum that silently keeps no
  attachments.
- **The gate verifies the forum roles.** `20_verify.sql` checks both groups,
  both logins, the memberships, that no login sits inside another service's
  group, and that no runtime role is a superuser; the forum stage now runs it.
- **The forum migrations come from pgdb.** The gate's default path is
  `/app/pgdb/src/forum/migrations`. The copy in this repository is left in place
  for reference and is not what the gate applies.

**Not done:** `FORUM_SERVICE_TOKEN` and `SERVICE_TOKENS`, `CORE_URL` on the
forum host, and the `CONTENT_TOKEN_SECRET`/`CURSOR_SECRET` pair are listed in
`docs/deploy.md` section 6 rather than created here; and the deploy step that
starts a service is still outside this tree.

