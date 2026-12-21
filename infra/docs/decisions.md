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

## D11. Every bucket is SSE-KMS with one key

**Default:** one customer-managed key for all four buckets, one for RDS.

**Why:** a customer-managed key is what lets access be revoked at the key
level, and the key policy is where the log-delivery service is allowed to
write. Bucket-key encryption is on, which keeps the KMS request cost flat.

**Not done:** a key per bucket or per data class. Worth it if the audit archive
must be readable by a different set of people than course content.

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
