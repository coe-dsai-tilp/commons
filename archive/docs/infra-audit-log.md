# Infra audit log

**Status.** Draft, 2026-12-21. Written by Claude for the user to resolve together. Nothing here is decided.

**Scope.** The Terraform tree in `infra/` on branch `riya-and-harsh` (commit `29f9696`, 24 commits ahead of `develop`). Two questions:

1. How far does it conform to, or deviate from, the mermaid diagram and the allowed-connections table in [docs/architecture.md](../../docs/architecture.md)?
2. What is still open?

## What was checked

I read these files in full: `infra/README.md`, `docs/decisions.md`, `docs/review-findings.md`, `modules/network/main.tf`, `modules/storage/main.tf`, `modules/compute/main.tf`, `modules/compute/iam.tf`, `modules/compute/user_data.sh.tftpl`, `main.tf`, and the alerts module header. I searched `variables.tf`, the database module and the CI workflow for specific settings.

## What was not checked

- Nothing was run. No `terraform validate`, `plan` or `check.sh`, and no AWS call. Every finding below comes from reading the code.
- Not read in depth: `modules/database/` (secrets, SQL), `modules/maintenance/` (documents, scripts, schedules), `modules/queue/`, `docs/deploy.md`, `docs/rbac-consistency.md`, `variables.tf` beyond the settings named.
- The "validated" in the commit messages was not tested. I do not know what was validated.
- AWS and provider behaviour is stated from memory where marked. X9 and X14 were later checked against AWS documentation (search summaries, not full pages). The rest was not.
- Application behaviour (nginx or Caddy config, the API, Keycloak) is outside this tree, so the application half of each connection is not checked.

## Counts

| Severity | Deviations |
|----------|-----------|
| High | 3 |
| Medium | 7 |
| Low | 4 |
| Total | 14 |

High means a connection the diagram needs cannot work, or a stated security rule is not enforced. Medium means a documented or undocumented departure that needs your acceptance. Low means drift or a small hole. Severity is my judgment.

## How to leave remarks

Write remarks as blockquote lines that start with `> BVR:`, directly under the item they are about. Use `> BVR decision:` for the final call. Every item has an empty `> BVR:` line.

```
    > BVR: your remark, in as many lines as you want.
    > BVR decision: option 2.
```

Find them all with:

```
grep -n '^> BVR' archive/docs/infra-audit-log.md
```

My replies start with `> CLAUDE:`. An item is resolved when it has a `> BVR decision:` line.

## 1. Conformity to the mermaid

Each element and arrow of the diagram, then the rows of the table that the diagram does not draw. C = conforms, P = partly, D = deviates, N = not in this tree. The number is the item below.

| Diagram element | In the tree | Mark |
|-----------------|-------------|------|
| WWW to Cloudflare, HTTPS 443 | Outside Terraform. The README and D15 say Cloudflare stays manual | N |
| Admin to EC2 over SSM (proposed) | No key pair, no SSH, `AmazonSSMManagedInstanceCore` on every role. Needs outbound 443 and has no session logging | P, X1, X9 |
| VPC | One VPC, public, private and isolated database subnets | C |
| One EC2 group holding proxy, API and DB | Four instances (edge, api, worker, forum). The DB is RDS | D, X5, X10 |
| Private network around API and DB | API, worker and forum in private subnets. DB in subnets with no route out. SGs admit only the edge to the API and forum | C |
| Cloudflare to reverse proxy, HTTPS 443, Cloudflare only | SG allows 443 from Cloudflare's published IPv4 ranges. Port 80 is open to the world by default | P, X2, X4 |
| Reverse proxy to API, HTTP | Edge SG to API SG, port 8080. Forum on 8081 | C, but see X1 |
| API to DB, DB port | API SG to DB SG, 5432. Worker and forum too | C, but see X1 |
| Cloudflare to private storage, public prefix only | Not built. The edge serves the public prefix from the private bucket (D5) | D, X7 |
| API to storage, HTTPS, IAM | Role writes to `uploads` through the S3 gateway endpoint. It can also read all of `content` | C, X8 |
| DB to storage, backups (proposed) | RDS backups and PITR, managed by AWS. Nothing goes to the storage buckets | D, X6 |

Rows of the allowed-connections table that the diagram does not draw:

| Table row | In the tree | Mark |
|-----------|-------------|------|
| Worker to storage, IAM | Worker role reads `uploads`, writes `content`, `forum` and `archive` | C |
| API to identity broker (Keycloak) | No broker, no host, no rule | N, Q6 |
| Reverse proxy to API, internal auth | Same port as the proxy to API path. The application side is not in the tree | C (network only) |
| Reverse proxy to storage, gated prefix, VPC endpoint | Gateway endpoint, and a bucket policy that denies object calls from anywhere else | C |
| Cloudflare to storage, Logpush (proposed) | The archive bucket policy denies writes from outside the VPC endpoint | D, X3 |
| Admin to EC2, SSM | See above | P |

Frozen decisions in `architecture.md` that the tree touches:

| Decision | In the tree | Mark |
|----------|-------------|------|
| IST everywhere | RDS parameter group `timezone`, `TZ` and `localtime` in the user data | C |
| AWS ap-south-1, S3 not R2 | Region is a variable, default `ap-south-1`. S3 only | C |
| Publicly trusted certificate at the origin (ACME) | Not built. The README says it is a step on the instance | N, Q3 |
| Origin lockdown swappable: IP allowlist plus mTLS or a secret header | IP allowlist only | P, X2 |
| Read the real client IP from a configurable header | Application and proxy config, not in the tree | N |
| Logpush to S3 in India | See X3 | D |
| No application logic in Workers, portable DNS | Cloudflare is not in the tree | N |

## 2. Deviations

Ordered by severity, then number.

### X1. No security group has an egress rule

**Severity:** High  
**Diagram:** every arrow  
**What I found:** No `egress` appears anywhere in `infra/`. Every `aws_security_group` is created with no inline rules and no `aws_vpc_security_group_egress_rule` exists. As I understand the AWS provider documentation, Terraform removes the default allow-all egress rule from a new security group. If so, no instance can start a connection: not the edge to the API, not the API to the database, not an instance to SSM, Secrets Manager, SQS or S3. I have not run a plan, so this is unconfirmed.  
**Affected files:** `modules/network/main.tf` (security groups)

**Options**

1. Add explicit egress per group: edge to API and forum ports, API, worker and forum to the DB group on 5432, 443 to the S3 prefix list, 443 to the internet through the NAT for the rest. **(recommended)**
2. Add allow-all egress to each group. Simple, but it gives up the "anything not listed is denied" line in `architecture.md`.
3. Confirm in a first plan before deciding.

> BVR:

> HARSH/RIYA (2026-12-21): Implemented as option 1 in `modules/network/main.tf`: explicit egress per group, the edge to the API on 8080 and the forum on 8081, api/worker/forum to the db group on 5432, 443 to the S3 managed prefix list, 443 to the internet through the NAT, and DNS to the VPC resolver. Nothing else. Recorded as decision D19 and marked there as implemented pending your approval, because X1 has no decision line. Two connections we did not open, which need a decision: the forum calling the API, and the API calling the forum (`docs/api-internal.md` sections 1 and 5). The forum cannot work without them, and `docs/architecture.md` does not list them.

> BVR: Two connections we did not open: Yes, they need
> to be opened up.

> HARSH/RIYA (2026-12-22): Opened. Three rules in `modules/network/main.tf`, each on both sides, because a connection needs the rule on the host that starts it and on the host that answers: the forum to the API on 8080 (`docs/api-internal.md` section 1: permissions, run scope, user lookup, notices), the API to the forum on 8081 (section 5: the staff note when a Run is rejected), and the workers to the forum on 8081 (section 5: the erasure, which runs on the worker because that is the host the `user.erasure` job runs on). D19 is corrected to match: it recorded all three as not opened.

### X2. The origin is locked by IP only

**Severity:** High  
**Diagram:** Cloudflare to reverse proxy, "Cloudflare only"  
**What I found:** The 443 rule admits Cloudflare's IP ranges. Those ranges serve every Cloudflare customer, so another account can send traffic to this origin through Cloudflare with any Host header. The frozen decision asks for an IP allowlist plus mTLS or a secret header. The tree has the IP half only. D15 and the README leave the rest to the proxy config, which is not in the tree.  
**Affected files:** `modules/network/main.tf` (`edge_https`); `variables.tf` (`edge_allow_cidrs`)

**Options**

1. Authenticated Origin Pulls (mTLS) at the proxy, with the Cloudflare client CA. **(recommended)**
2. A secret header set by a Cloudflare rule, checked by the proxy.
3. Accept IP only for the pilot, and write it down.

> BVR (Decision): Option 3.

> HARSH/RIYA (2026-12-21): Recorded in `infra/README.md` under Accepted risks, with the Host-header consequence spelled out, and the nginx default server that drops unknown Hosts noted there as the cheap mitigation. Nothing in Terraform changed: the 443 rule was already the IP allowlist.

### X3. Cloudflare Logpush cannot write to the archive bucket

**Severity:** High  
**Diagram:** table row "Cloudflare to Storage (S3), Logpush"  
**What I found:** The archive bucket policy denies `PutObject` and the other object calls unless the request comes through the VPC endpoint. Logpush writes from Cloudflare's network. The only exception is the S3 log delivery service. No principal or role exists for Logpush either.  
**Affected files:** `modules/storage/main.tf` (`restricted`, `archive` policies)

**Options**

1. A separate logs bucket for Logpush, with a policy that admits only the Logpush principal, and the same retention in India. **(recommended)**
2. Add a Logpush exception to the archive bucket policy.
3. Drop Logpush for now. Edge logs then leave India or are lost.

> BVR (Decision): Option 1. 

> HARSH/RIYA (2026-12-21): Built. A separate `logpush` bucket, SSE-S3, TLS only, versioned, with the archive lifecycle (Glacier IR at 90 days, seven years), and a policy whose only allowed writer is the role named in `logpush_role_arns`. That variable is empty by default, so the bucket exists and accepts nothing until the Cloudflare role is created and its ARN supplied. Decision D17.

### X4. Port 80 is open to the world by default

**Severity:** Medium  
**Diagram:** Cloudflare to reverse proxy, 443 only  
**What I found:** `edge_allow_http` defaults to `true` and the rule is `0.0.0.0/0`. The diagram and the table list no port 80. The reason is ACME http-01 and redirects.  
**Affected files:** `modules/network/main.tf` (`edge_http`); `variables.tf` (`edge_allow_http`)

**Options**

1. Default to `false`, issue the certificate with DNS-01, and let Cloudflare do the redirect. **(recommended)**
2. Keep it, and limit it to Cloudflare's ranges.
3. Keep it open and write it down.

> BVR: @Harsh/Riya: Is this intended?

> HARSH/RIYA (2026-12-21): It was not intended, it was the ACME path. Taken as option 1: `edge_allow_http` now defaults to false, the certificate is issued by DNS-01, and Cloudflare answers the HTTP to HTTPS redirect. That also settles Q3. The cost is a DNS API token to hold and rotate; the alternative kept port 80 open to the whole internet, which the table says is not there. Decision D16.

### X5. The database is RDS, not a server in the EC2 group

**Severity:** Medium  
**Diagram:** "DB Server" inside EC2 and the private network  
**What I found:** Decision D1 swaps in RDS PostgreSQL 16, single instance, in isolated subnets, one instance for both `commons` and `forum` (D2). The tree states this openly and gives a reason: PITR is a setting. It changes the diagram, the backup path (X6) and who runs the server. `architecture.md` was not updated.  
**Affected files:** `infra/docs/decisions.md` D1, D2; `docs/architecture.md`

**Options**

1. Accept RDS and redraw the diagram. **(recommended)**
2. Return to a server you run, and rewrite the database module.
3. Accept RDS, but give the forum its own instance now (D2).

> BVR: @Harsh/Riya: What’s your rationale behind the
> decision?  Also consider the relative cost: at what
> load do you break even?

> HARSH/RIYA (2026-12-21): Rationale: PITR, automated backups, patch windows, and a restore path that does not depend on a script we wrote and never ran. On a server we run, the same thing is a timer, a WAL archive, a restore script and a drill, and the review's own finding was that nobody had written the first three. Break-even, honestly: at the pilot's size the RDS premium is a small monthly number and self-hosting costs hours of attention every month, so it does not break even on price at any pilot load. It inverts only at a scale where someone is paid to run Postgres anyway, and that is the point to revisit it, not a load figure we can defend today. Two numbers we are deliberately not quoting from memory: the instance-hour difference and the storage delta. Both need the price list before anyone repeats them.

> BVR: “self-hosting costs hours of attention every
> month”--I disagree.
>
> I’d elaborate it as: A self-hosted Postgres costs hours
> every month: patching, backups, restore drills,
> major-version upgrades, disk growth and monitoring.
>
> - Patching and major upgrades: Postgres minor releases
>   are infrequent, and a breaking major upgrade needs
>   human work on RDS too. RDS only helps a little here,
>   by taking a snapshot before the upgrade.
> - Disk growth: At pilot volume this isn't a live
>   concern.
> - Monitoring: Postgres itself rarely fails. I'd still
>   watch for failures of the host and the disk.
> - Restore Drills: One restore into a scratch database,
>   done once and then after any change to the dump
>   script, is enough.
> - Dumps: Remember the three gaps:
>   - If the dump lands on the same disk as the database,
>     one disk failure loses both. It needs to go
>     off-host, for example to S3.
>   - The dump contains minors' data, so it must be
>     encrypted and access-controlled.
>   - A dump gives you recovery to the last dump, not to
>     a point in time. If the pilot can lose a day of
>     data, that's acceptable. That should be a written
>     decision.
>   - A cron job that fails does so silently.  So use a
>     `system.timerd` instead.  Timestamp the dumps,
>     prune the least recent by logic.
> - A full disk is the one hard failure. On EBS, a full
>   volume stops Postgres. A single disk-usage alert
>   avoids it, and you don't need dashboards.
> 
> Net position:
>
> Self-hosting is fine for a pilot if three things are
> in place:
> 1. Encrypted dumps copied off-host.
> 2. One tested restore.
> 3. Health checks that cover backup age and disk usage.
>
> With those, the gap with RDS is mostly PITR and the
> compliance story.  We can deal with that later.

> HARSH/RIYA (2026-12-22): Taken, and the line above is withdrawn: "self-hosting costs hours of attention every month" was the wrong way to put it. The breakdown is right and most of it is the same work on RDS. If the database team chooses a server we run, the infra position is sir's three conditions and nothing more: encrypted dumps copied off host, one tested restore, and health checks on backup age and disk usage. What that path gives up is PITR: recovery is to the last dump, and D10a's half-hourly tier is the copy a restore starts from, so the exposure is thirty minutes rather than the day an earlier draft of this note accepted. Whether the pilot runs RDS or a server we run is Keshav's and Rabeeh's call, not infra's, and this tree stays on RDS until they make it.

### X6. Backups do not go to the private storage bucket

**Severity:** Medium  
**Diagram:** DB to storage, backups (proposed)  
**What I found:** RDS keeps automated backups for 7 days and takes a final snapshot on delete, encrypted with a customer-managed key. That is a different path from the diagram. Nothing is copied to the archive bucket, so a restore depends on RDS alone. The retention is short, and no restore has been run (D9).  
**Affected files:** `modules/database/main.tf`; `infra/docs/decisions.md` D9

**Options**

1. Accept RDS backups and redraw the diagram. Add a scheduled logical dump to the archive bucket later. **(recommended)**
2. Add the dump now, as a worker job.
3. Raise retention to 35 days and stop there.

> BVR: @Harsh/Riya: With a self hosted PGSQL, this
> would be just another systemd.timer or cronjob?

> HARSH/RIYA (2026-12-21): Yes, and that is the cost. A
> systemd timer running pg_dump gives periodic dumps
> and nothing else: no point in time, no WAL, no
> verification, no copy off the box. Matching the
> seven-day PITR in D9 means a timer for the base
> backup, continuous WAL archiving, a retention pruner,
> a restore script that has actually been run, and an
> alarm for when archiving stops. Four moving parts and
> someone who notices when they break, against one
> setting on RDS.

> BVR: Right. But.
>
> Consider the following design. 
>
> 1. Keep 48 half-hourly backups (for a day). 
> 2. Keep 49 3-hourly backups (for a week).
> 3. Keep 31 daily backups (for a month earlier).
> 4. Keep 52 weekly backups (for a year earlier).
> 5. Keep 6-monthly backups otherwise.
>
> 1,2,3,4: Glacier IR : about 180 copies
>
> 5: Glacier Deep Archive : inserted once every six
> months.
>
> compressed db dumps, timestamped, and pruned by least
> recent principle.
> 
> “someone who notices when they break”: that’s what we
> are defending against, as designers/architects.

> HARSH/RIYA (2026-12-22): Adopted as the design, replacing the "four moving parts and someone who notices" answer above. The rotation is 48 half-hourly copies (a day), 49 three-hourly (a week), 31 daily (a month), 52 weekly (a year), and one every six months beyond that: about 180 objects in Glacier Instant Retrieval, with the six-monthly ones in Deep Archive. Compressed, timestamped dumps, pruned by least recent. A systemd timer rather than a cron job, because a cron job that fails is silent and a failed timer shows in `systemctl --failed` and in the journal. The three gaps sir names are the acceptance: off-host, meaning the archive bucket the worker role already writes; encrypted, meaning the dump is encrypted before it leaves the host as well as SSE-KMS at rest, because the bucket key does not protect the file while it sits on the instance; and an RPO equal to the dump interval. A full EBS volume stops Postgres, so one disk-usage alarm, and one alarm on backup age. The plumbing is infra's; what a restore has to actually contain is the database team's.

### X7. Cloudflare does not read the public prefix. The edge serves it.

**Severity:** Medium  
**Diagram:** Cloudflare to private storage, "CNAME, authenticated origin, public prefix only"  
**What I found:** Decision D5 replaces the direct read with the origin serving the bytes and Cloudflare caching them. The reason given is sound: a private S3 bucket cannot be read portably by Cloudflare. The effect is that the edge role reads the whole `content` bucket, gated and public, and the bucket policy has no prefix rule. "Reads only `public/runs/<run_id>/<rev_no>/`" was the point of the diagram arrow. The origin also carries the public traffic that the CDN path was meant to take off it.  
**Affected files:** `infra/docs/decisions.md` D5; `modules/compute/iam.tf` (`edge`); `docs/architecture.md`

**Options**

1. Accept D5 and amend `architecture.md`. Keep the cache rules strict so hits stay at the edge. **(recommended)**
2. Restore the diagram: Cloudflare reads S3 directly, with a signing proxy. This costs the portability the edge decision wants.
3. Accept D5, and split the public prefix into its own bucket so the edge role cannot read gated files.

> BVR (Decision): Option 1.

> HARSH/RIYA (2026-12-21): Accepted, and recorded twice: `infra/README.md` under Accepted risks, and `docs/decisions.md` D5 with the date. `docs/architecture.md` stays as the design intent per X10, so the amendment lives in `infra/` rather than in the design document.

### X8. The API role can read every content object

**Severity:** Medium  
**Diagram:** API to storage, and the table row "the API returns the S3 key and never reads the bytes"  
**What I found:** The `ReadContentKeys` statement gives `s3:GetObject` and `s3:ListBucket` on the whole `content` bucket. That lets a compromised API read gated course files. The comment in `iam.tf` says the API never reads content bytes. `ListBucket` alone would cover listing keys.  
**Affected files:** `modules/compute/iam.tf` (`api`)

**Options**

1. Remove `GetObject` and keep `ListBucket`. Add back only what the API turns out to need. **(recommended)**
2. Keep it and record the reason.

> BVR: @Harsh/Riya: This needs to be investigated further.

> HARSH/RIYA (2026-12-21): Investigated. `docs/architecture.md` (the gated-file row) says the API returns the S3 key and never reads the bytes, and `docs/api-internal.md` gives the API no content read: the content host asks the API whether a file may be served, then streams it itself. Nothing in the tree needs `GetObject` on content. Removed: the statement is now `ListContentKeys`, `s3:ListBucket` on the bucket only. If the API later needs an existence check, `HeadObject` needs `GetObject` on the one prefix, not on the bucket. Decision D21.

### X9. SSM access has two missing prerequisites

**Severity:** Medium  
**Diagram:** Admin to EC2, SSM (proposed)  
**What I found:** (1) SSM needs outbound 443 from each host, which X1 blocks, and goes through the NAT because interface endpoints are off (D7). (2) The comment in `compute/main.tf` says the session is audited. Nothing configures session logging. Session start and end appear in CloudTrail, but the commands do not appear unless Session Manager logging goes to S3 or CloudWatch. That is my recollection of AWS behaviour, not checked.  
**Affected files:** `modules/compute/main.tf`, `modules/compute/iam.tf`; `modules/network/main.tf`

**Options**

1. Fix X1, add a Session Manager preferences document that logs to CloudWatch, and give the roles the matching permission. **(recommended)**
2. Accept CloudTrail only.


> CLAUDE (2026-12-21): You are right about inbound. Session Manager needs no inbound port on the instance, and the agent opens every connection itself. X9 never asked for inbound 443. It says the host needs **outbound** 443, to the Systems Manager endpoints (`ssm`, `ssmmessages`, and `ec2messages` for older agents). The edge host's inbound 443 is a separate rule, for Cloudflare traffic, and SSM does not use it.
>
> - **Outbound path.** Over the NAT gateway, or over VPC interface endpoints, which the tree turns off (D7). With interface endpoints, the endpoint security group needs inbound 443 from the hosts' subnets. That is the only "443 open" SSM can need.
> - **Why X9 still stands.** X1 leaves every host with no outbound rule, so the agent cannot register. Fixing X1 fixes this.
> - **`ec2messages`.** AWS says agents from 3.3.40.0 use `ssmmessages` instead, and some newer Regions have no `ec2messages` endpoint. I did not check the agent version on the Amazon Linux image the tree uses, and the tree's endpoint list includes `ec2messages`. Low risk, worth a check.
> - **Not checked.** I read AWS documentation through a search, not the full pages. Some pages are over a year old.
>
> Sources: [Session Manager prerequisites](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-prerequisites.html), [VPC endpoints for Systems Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/setup-create-vpc.html), [Troubleshooting SSM Agent](https://docs.aws.amazon.com/systems-manager/latest/userguide/troubleshooting-ssm-agent.html).

> BVR:

> HARSH/RIYA (2026-12-21): Built, option 1. The compute module creates a Session-type preferences document, `${name}-session-preferences`, streaming to `/aws/ssm/${name}/sessions` with a year of retention, plus the output that names it. Administrators have to pass `--document-name` or the session uses the AWS-managed default and is not logged; that is in `docs/deploy.md`. No instance permission was added, because the SSM service writes the log, not the instance, and `AmazonSSMManagedInstanceCore` already covers registration. Outbound 443 comes with X1. Not done: a customer-managed key on the log group, which would need a key policy for the SSM service. Decision D20. **Cross-reference (2026-12-22):** X9 has no addendum of its own in this log; D20 in `infra/docs/decisions.md` is the answer, and the code that implements it is `modules/compute/main.tf` (`aws_ssm_document.session_preferences` and `aws_cloudwatch_log_group.ssm_sessions`). A session started without `--document-name` is still not logged, which is a runbook step, not a Terraform one.

### X10. The diagram is out of date


**Severity:** Low  
**Diagram:** whole  
**What I found:** The tree has parts the diagram does not draw: four hosts and the forum, a NAT gateway, an S3 gateway endpoint, flow logs, two KMS keys, an SNS alert topic, an SQS queue and dead-letter queue, and two SSM documents for jobs. The queue and worker are in the table but not in the diagram.  
**Affected files:** `docs/architecture.md`

**Options**

1. Update the diagram after X5, X6 and X7 are settled, and add the new parts. **(recommended)**
2. Leave the diagram as the design intent, and record what is built in `infra/README.md`.

> BVR (Decision): Leave the diagram as the design
> intent, and record what is built, alongside.

> HARSH/RIYA (2026-12-21): Recorded in `infra/README.md`, in the section named after this finding, listing the four hosts, the NAT gateway, the gateway endpoint, flow logs, two keys, the alarm topic, the queue and dead-letter queue, the two SSM documents and the two log buckets. `docs/architecture.md` is unchanged.

### X11. The CI workflow is in the wrong place

**Severity:** Low  
**Diagram:** none  
**What I found:** The workflow is `infra/.github/workflows/validate.yml`. GitHub reads workflows only from `.github/workflows` at the repository root. In this repository `infra/` is a folder, so I expect the workflow never runs.  
**Affected files:** `infra/.github/workflows/validate.yml`

**Options**

1. Move it to the root `.github/workflows/` and set `working-directory: infra`. **(recommended)**
2. Leave it. `infra/` may move to its own repository.

> BVR (Decision): Option 2.

> HARSH/RIYA (2026-12-21): Left where it is. Noted in `infra/README.md` so nobody expects it to run, and so it starts working unchanged if `infra/` ever becomes its own repository.

### X12. Statements in the tree's own docs are stale

**Severity:** Low  
**Diagram:** none  
**What I found:** `infra/docs/review-findings.md` says there is no SNS topic, but the alerts module has one. The README names a `coe-dsai-tilp/commons` and an `rbac` repository that are not in this repo. "Nothing has been applied" and "validate and tflint pass" are claims I did not test.  
**Affected files:** `infra/README.md`, `infra/docs/review-findings.md`

**Options**

1. Correct them in the next pass. **(recommended)**
2. Leave.

> BVR: @Harsh/Riya: For you.

> HARSH/RIYA (2026-12-21): Fixed in `infra/docs/review-findings.md` and `infra/README.md`: the SNS claim (the alerts module creates the topic and `alarm_actions` defaults to it, so the email subscription is the optional part), the access-log destination, the CI line, the bucket count and the decision count. The two repositories the README names are external to this one, and it now says so.

### X13. Metadata hop limit is 2 on every host

**Severity:** Low  
**Diagram:** none  
**What I found:** IMDSv2 is required, which is good. The hop limit of 2 lets a container on the host reach the instance role. With no container runtime yet, 1 is enough. Fine if the application will run in containers, since `container_image` suggests so.  
**Affected files:** `modules/compute/main.tf`

**Options**

1. Keep 2 and note the reason. **(recommended, if containers are the plan)**
2. Set 1 until containers are used.

> BVR: Not to be decided, yet.

### X14. S3 access logs go to a KMS-encrypted bucket

**Severity:** Medium (confirmed against AWS documentation, 2026-12-21)  
**Diagram:** none  
**What I found:** Every bucket, `archive` included, uses SSE-KMS by default. Three buckets log to `archive` with S3 server access logging. AWS documents that a server access log destination bucket must use SSE-S3 (S3 managed keys) as its default encryption. With SSE-KMS, delivery may produce log objects encrypted with a key the service cannot use, or fail. The key policy has a statement for log delivery, which suggests the author thought it works. It does not change the documented rule. So the S3 access logs the tree promises (`review-findings.md`: "every bucket logs to the archive bucket") may never arrive, and nothing alarms on it.  
**Affected files:** `modules/storage/main.tf` (`aws_s3_bucket_logging`, `s3_key`, encryption)

**Options**

1. Give server access logs their own destination bucket with SSE-S3 default encryption, the same TLS and VPC endpoint rules, and the archive lifecycle. Keep `archive` on SSE-KMS for audit archives. Drop the `S3LogDelivery` statement from the key policy if nothing else needs it. **(recommended)**
2. Move `archive` itself to SSE-S3. Simpler, but it loses key-level control over the audit archive (D11).
3. Turn off server access logging and rely on CloudTrail data events. That costs more per request.

> BVR: Has SSE-KMS been suggested yet?

> CLAUDE (2026-12-21): I read your question as: is SSE-KMS my suggestion for the log bucket? No. SSE-KMS is what the tree already does, on every bucket including `archive`. My options do not suggest it for the log target. The documented rule is SSE-S3 for a server access log destination, so the fix is a separate SSE-S3 log bucket (option 1), or moving `archive` to SSE-S3 (option 2). If you meant something else, say so under this remark.
>
> Sources: [Default encryption: destination bucket for server access logs must use SSE-S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/default-bucket-encryption.html), [Using SSE-KMS](https://docs.aws.amazon.com/AmazonS3/latest/userguide/UsingKMSEncryption.html), [AWS re:Post thread](https://repost.aws/questions/QUTiB-G7t7RqiKojnVCXy_lw/s3-access-logging). I read search summaries of these pages, not the full pages.

> BVR (Decision): Option 1.

> HARSH/RIYA (2026-12-21): Built. An `access-logs` bucket, SSE-S3, endpoint-only for object operations plus the log delivery service, with the archive lifecycle; the uploads, content and forum buckets log there; `archive` keeps SSE-KMS and the log-delivery statement is gone from the key policy. Decision D18. Not done: an alarm for when delivery stops.

## 3. Open questions


Some come from the tree's own docs. Some come from `architecture.md`, which lists five of its own at the end. Where it does, the question says so.

### Q1. Which reverse proxy, and who writes its config?

`architecture.md` open question: nginx or Caddy. The tree does not choose. The user data installs nothing, so the edge runs nothing today. Needed: virtual hosts for the API, content and forum, the internal-auth subrequest for gated files, the client IP header, rate limits and cache rules.

> BVR (decision): nginx

> HARSH/RIYA (2026-12-21): nginx. The configuration itself is not in this tree yet, and who writes it is still open. Our answer to that is the application's repository, next to the vhosts it serves, not Terraform.

> CLAUDE (2026-12-21): **Partly answered.** nginx is chosen. Still open: who writes the nginx config, and where it lives. The tree installs nothing yet. With X2 decided as IP only, the config needs no client-certificate or secret-header check. It still needs the vhosts, the gated-file subrequest, the client IP header, rate limits and cache rules listed above.

### Q2. How is the origin locked, beyond IP?

See X2. Which one: mTLS, a secret header, or both? Who rotates it?

> BVR: 

> CLAUDE (2026-12-21): **Answered by X2, option 3.** IP allowlist only for the pilot. No mTLS and no secret header, so nothing to rotate. The `edge_allow_cidrs` list still needs a refresh (Q12). The accepted risk is that any Cloudflare customer can reach this origin with a chosen Host header. Please record the acceptance in `infra/README.md` or `architecture.md`. _(Suggestion, not decided: an nginx default server that drops requests with an unknown Host.)_

### Q3. How is the origin certificate issued?

The frozen decision asks for a publicly trusted certificate (ACME), not only a Cloudflare Origin CA one. http-01 behind a proxying Cloudflare, with port 80 limited, may not work. DNS-01 needs a DNS token on the host or a job. See X4.

> BVR:

> CLAUDE (2026-12-21): **Still open.** It waits on X4 (port 80), which you passed to @Harsh/Riya. nginx is now chosen, so the client is a certbot or acme.sh style tool. The choice between http-01 and DNS-01 is the X4 choice.

> HARSH/RIYA (2026-12-21): Settled with X4: DNS-01, so the origin never needs port 80. acme.sh or certbot with a DNS API token on the edge, and the token is the new secret to hold and rotate.

### Q4. What outbound access do the servers need?

`architecture.md` open question 2, and X1. A first list from the tree and the docs:

- AWS: SSM, Secrets Manager, SQS, S3, CloudWatch, KMS.
- The identity broker, for signing keys.
- A container registry to pull the image. The tree provisions none.
- OS package updates.
- The Notice and email path, if the API sends mail.

Which of these go through the NAT, which through endpoints, and is there a destination allowlist?

> BVR:

> CLAUDE (2026-12-21): **Still open.** It waits on X1 (no decision yet). From X9: SSM needs outbound 443 only and no inbound port. Add the ACME endpoint (Q3) and Logpush-unrelated destinations to the list once X4 is decided.

> HARSH/RIYA (2026-12-21): As built: SSM, Secrets Manager, SQS, CloudWatch, KMS, the identity broker, the CA and OS package updates go out on 443 through the NAT. S3 goes to the managed prefix list through the gateway endpoint, so it never touches the NAT. DNS goes to the VPC resolver only. No destination allowlist: maintaining S3, SSM and package-mirror ranges is a bigger change than the pilot justifies. Interface endpoints stay off per D7.

### Q5. Where do application and proxy logs go?

`architecture.md` open question 3. The tree attaches the CloudWatch agent policy, but has no agent configuration, no application log group and no retention for application logs. Flow logs (one year, CloudWatch) and S3 access logs (archive bucket) exist. Edge logs depend on X3. The design wants logs in India for a stated period, and a 3-2-1 copy (decision 10, later).

> BVR:

> CLAUDE (2026-12-21): **Partly answered.** Decided: Logpush gets its own logs bucket (X3, option 1), and S3 access logs get their own SSE-S3 destination bucket (X14, option 1). Unclear: are those two the same bucket? One bucket cannot serve both, since Logpush writes from outside the VPC endpoint and the access-log bucket is endpoint-only. I assume two. Still open: nginx and application log destination, the CloudWatch agent config, retention for each, and the 3-2-1 copy.

> HARSH/RIYA (2026-12-21): Two buckets, as assumed: `access-logs` (SSE-S3, endpoint-only plus the log delivery service) and `logpush` (SSE-S3, Cloudflare's role only). Unchanged by us and still open: where nginx and application logs go, the CloudWatch agent configuration, retention per stream, and the 3-2-1 copy.

> HARSH/RIYA (2026-12-22): Answered and built. One log group per stream, a year each: `/<name>/edge/nginx-access`, `/<name>/edge/nginx-error`, `/<name>/<role>/app` and `/<name>/<role>/cloud-init`. The CloudWatch agent configuration is written at first boot by `modules/compute/user_data.sh.tftpl`, from a map in the module, so the group names in the agent cannot drift from the groups Terraform creates. The application log is `/var/log/commons/app.log`, created at boot; a service that writes only to stdout and the journal is not collected yet, and writing that file is the one thing this design asks of the application. Still open: the 3-2-1 copy (design decision 10). Not a proxy or application stream but fixed in the same pass: RDS's own exported `postgresql` and `upgrade` groups now have a year of retention instead of never expiring.

### Q6. Where does the identity broker run?

The table says Keycloak, self-hosted, India region, proposed. The tree has no host, no database, no security group rule and no secret for it. The API needs to reach it. Is it in the pilot?

> BVR:

### Q7. Where does the container image live, and who builds it?

`container_image` is empty by default, the migration gate refuses to run without it, and the tree has no registry. The README says no deploy pipeline exists. What registry, what build, and what pulls it onto each host?

> BVR:

> HARSH/RIYA (2026-12-22): The registry half is built, and only that half. `modules/registry` creates one ECR repository, `${name}/app`, with immutable tags, scan on push, untagged layers expired after seven days and the last thirty tagged images kept. Every instance role can pull from it and do nothing else with it. What is still open, and is not Terraform: who builds the image and what pushes it. The tag is the commit, so `container_image` is `<repository-url>:<commit>`, and an immutable tag cannot come to mean different bytes after a deploy.

### Q8. Does the pilot accept single points of failure?

D3 (one host per role, no auto scaling), D6 (one NAT gateway), D8 (RDS Multi-AZ off). With one NAT, an AZ loss also removes SSM access. Is the pilot allowed this, and until when?

> BVR:

### Q9. Is the forum on shared infrastructure acceptable?

The forum design says its own database and its own deployment. The tree gives it a host and a bucket of its own, but it shares the RDS instance (D2), the KMS key (D11), the NAT and the edge (D4). Does that meet "separate service" for the pilot?

> BVR:

### Q10. How do service credentials get created?

`docs/api-internal.md` says one credential per calling service, made by Terraform outside this repository. The tree has no OIDC client resources and no broker (Q6). Who creates the forum and content-host clients?

> BVR:

### Q11. Archive retention and object lock

D10: 7 years is a placeholder, and object lock is not enabled. Object lock must be set when the bucket is created. Does a records rule need it? This is a legal question and blocks the first write to the archive.

> BVR:

### Q12. Who owns the Cloudflare side?

D15: DNS, WAF, rate limits and cache rules stay manual. The `edge_allow_cidrs` list changes over time, so a refresh job or a check is needed. The data processing agreement with Cloudflare is not signed yet, as far as the docs say. Is the zone to be put under code, and when?

> BVR:

### Q13. Hardware clock sync and the client IP

`architecture.md` decisions 7 and 8, "one-time configuration at provisioning, do them early". Neither is in the tree. Amazon Linux uses the Amazon Time Sync Service by default _(my recollection, not checked)_. Decision 7 mentions a firewall or WAF exception. Is the default enough?

> BVR:

### Q14. When does the migration gate run, and who triggers it?

D13 and the README: an SSM document on the worker, run by hand. A failed gate must stop the deploy. Until a pipeline exists, who runs it, and is a manual run acceptable for the pilot?

> BVR:

## 4. Suggested order _(my suggestion, not decided)_

Status on 2026-12-21. Decided: X2 (3), X3 (1), X7 (1), X10, X11 (2), X14 (1), Q1, Q2. Deferred: X13. With @Harsh/Riya: X4, X5, X6, X8, X12. No remark yet: X1, X9, Q3 to Q14 except as noted above.

Status on 2026-12-22. X1 is answered and built: three internal connections. X9 carries its cross-reference to D20; its answer had been sitting under the X10 heading since the 21st, and X14's under section 3, and both are back with their items. X5 and X6 now take on sir's remarks of 2026-12-21 instead of arguing with them. Q5 and the registry half of Q7 are answered and built. Still with sir: X4, X8, X12, Q3, Q4 and Q14 for an acknowledgement; X13 and Q6 to Q13 for a decision. Still with the database team: X5 and X6, whose contents are theirs and whose plumbing is now written.

1. Settle X1 first, since nothing else works without outbound rules, and run a first plan.
2. Settle X4 and Q3 together (port 80 and the certificate).
3. Close X5, X6 and X8 after the answers from @Harsh/Riya.
4. The questions that block the first apply: Q4, Q6, Q7 and Q11.
5. Docs before `infra/` changes, as for `src/`.
