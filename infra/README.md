# commons infrastructure

Terraform for the course platform described in `coe-dsai-tilp/commons`. It
provisions what the design says exists: a private VPC in ap-south-1, PostgreSQL
with point-in-time recovery, six private buckets with lifecycle rules, the job
queue, four hosts, the IAM roles each one runs under, the secrets, and the two
scheduled jobs the design assumed somebody had written.

This tree has been applied once: a pilot stack on a test account on 2026-12-23,
destroyed afterwards. The defects that run found are fixed in the commits after
it, so what is here now is reviewed and validated but has not itself been
applied. There is no state file in the repository and no account id baked in.
`terraform validate` passes on the root and on all nine modules; see Checks at
the bottom.

This is release 0.1.0. What it adds, and why it is not 1.0.0, is in
`../CHANGELOG.md`. The short handover, with the cost per month and the teardown
traps, is `HANDOVER.md` beside this file.

## What it creates

| Layer | Resources |
|---|---|
| Network | VPC, two public subnets for the edge, two private subnets for the API, workers and forum, two isolated database subnets with no route to the internet, one NAT gateway, S3 gateway endpoint associated with every route table including the public one, flow logs to CloudWatch. Egress is explicit per security group: the edge to the API and forum ports, each service to the database on 5432, the three internal calls (forum to API 8080, API to forum 8081, worker to forum 8081), 443 to the S3 prefix list, 443 out through the NAT, DNS to the VPC resolver |
| Database | RDS PostgreSQL 16, single instance, two databases (`commons`, `forum`), a parameter group pinned to `Asia/Kolkata`, 7-day PITR, enhanced monitoring, performance insights, alarms |
| Storage | `uploads`, `content`, `forum`, `archive` buckets on one SSE-KMS key, plus `access-logs` and `logpush` on SSE-S3. All private, all refusing object access from outside the VPC endpoint except the two log buckets, which have to accept a service writer. Incomplete multipart uploads abort after 7 days everywhere |
| Queue | One standard queue plus a dead-letter queue, long polling, alarms on depth and age |
| Compute | Edge (nginx, public subnet, Elastic IP), API, worker, forum. No key pair, no SSH, SSM only, and every SSM session logged to CloudWatch. The CloudWatch agent is configured at first boot and ships nginx, application and cloud-init logs to a log group per stream, a year each. IMDSv2 required, encrypted root volumes |
| Registry | One ECR repository for the application image: immutable tags, scan on push, untagged layers expired after 7 days, the last 30 tagged images kept. Every instance role can pull from it and nothing else |
| IAM | One role and one instance profile per service, least privilege: the edge can only read content, the API can only write uploads and list content keys, the worker can read uploads and write content |
| Secrets | One Secrets Manager secret per database login, plus the RDS-managed master secret, plus one platform token: the forum callback credential Core presents and the forum checks. Nothing is committed and nothing appears in state in clear text except the generated passwords, which is why state is a secret |
| Jobs | Two SSM documents: the migration gate, and the hourly maintenance task. One EventBridge schedule invokes maintenance |

## Layout

```
.
├── main.tf                  module wiring
├── variables.tf             every environment value, with the pilot default
├── terraform.tfvars.example copy, edit, apply
├── modules/
│   ├── alerts/              the alarm topic every alarm publishes to
│   ├── network/             VPC, subnets, routing, endpoints, security groups, egress, flow logs
│   ├── storage/             buckets, lifecycle, policies, KMS key
│   ├── database/            RDS, parameter group, secrets, bootstrap SQL, alarms
│   ├── queue/               SQS and its dead-letter queue
│   ├── registry/            the ECR repository the image is pushed to
│   ├── platform/            the internal call credentials the services present to each other
│   ├── compute/             IAM, instances, Elastic IP, SSM session logging
│   └── maintenance/         SSM documents and the hourly schedule
├── docs/
│   ├── decisions.md         every default the design left open, and why
│   ├── deploy.md            the runbook: first apply, gate, restore, teardown
│   ├── review-findings.md   which review findings this closes
│   └── rbac-consistency.md  how the database roles match the rbac repository
└── scripts/check.sh         fmt, validate, module validate, tflint
```

## Before the first apply

1. Read `docs/decisions.md`. Twenty-three things are decided by default there,
   and several of them cost money or change the security posture.
2. Move the state to S3. The local backend is for a first look; two people
   applying the same tree with local state will fight. `docs/deploy.md` has the
   backend block.
3. Push the application image to the ECR repository in the `image_repository_url`
   output, and set `container_image` to `<repository-url>:<commit>`. The
   migration gate refuses to run without one, because the image carries `dbmate`
   and the migrations.
4. Check the Cloudflare ranges in `edge_allow_cidrs`. The default list is
   current but it changes.
5. Set `logpush_role_arns` if Cloudflare Logpush is wanted. Until the role
   exists in Cloudflare's dashboard and its ARN is here, the `logpush` bucket
   accepts no writes.
6. Confirm `aws_region`. `ap-south-1` is a frozen decision in the design, not a
   preference.

## The first apply, in order

```sh
terraform init
terraform plan -out pilot.tfplan     # read it; nothing is created yet
terraform apply pilot.tfplan
```

Then the migration gate, before any service starts:

```sh
aws ssm start-automation-execution ...   # not used here; the gate is a command
aws ssm send-command \
  --document-name commons-pilot-migrate \
  --instance-ids <worker-instance-id> \
  --parameters Stage=all,ImageUri=<image>
```

`docs/deploy.md` has the full sequence, including how to read the result and
what to do when the gate fails.

## What this does not do

- **No Cloudflare.** The edge provider is decided in the design, but its
  configuration is not Terraform's job here: DNS, WAF rules, rate limits and
  cache rules stay manual until the zone is under code. The origin is locked to
  Cloudflare's ranges, which is the AWS half of that decision.
- **No certificate automation.** The design wants a publicly trusted
  certificate at the origin (ACME), not only a Cloudflare Origin CA one, so the
  edge can move to another provider. That is an nginx step on the instance, not
  a Terraform resource. The method is decided: DNS-01, which is why port 80 is
  closed by default (decision D16).
- **No deploy pipeline.** The gate exists; nothing calls it automatically yet.
- **No connection pooler.** `docs/rbac-consistency.md` records where pgbouncer
  belongs and why it is not here.
- **No application.** This tree makes a place for the API and the workers. It
  does not install them: the image is deployed separately, and until it is,
  the instances run nothing.

## Accepted risks, and what is built that the diagram does not draw

Recorded here because `archive/docs/infra-audit-log.md` asks for it and because
`docs/architecture.md` stays the design intent rather than a description of this
tree.

**The origin is locked by IP only (X2, option 3).** Port 443 admits Cloudflare's
published ranges. Those ranges serve every Cloudflare customer, so another
Cloudflare account can send traffic to this origin with any Host header it
likes. There is no mTLS and no secret header for the pilot. The accepted risk
is stated here, which is what the decision asked for. The cheap mitigation when
someone has time: an nginx default server that drops requests with an unknown
Host header.

**The edge serves the public prefix (X7, option 1).** Cloudflare does not read
the content bucket directly. The edge reads it and Cloudflare caches it, which
means the edge role reads the whole `content` bucket and the origin carries the
first request for every public file.

**What is built that the diagram does not draw (X10, option 2).** Four hosts
including the forum; a NAT gateway; an S3 gateway endpoint; VPC flow logs; two
KMS keys; an SNS alarm topic; the SQS queue and its dead-letter queue; two SSM
documents for the scheduled jobs; the `access-logs` and `logpush` buckets. The
diagram in `docs/architecture.md` is deliberately unchanged.

**The CI workflow never runs (X11, option 2).** It sits at
`infra/.github/workflows/validate.yml`, and GitHub only reads workflows from the
repository root. Left there on purpose: if `infra/` moves to its own repository,
it starts working unchanged.

## Fixed in the 2026-12-22 pass

Seven things were wrong in a way that would have failed on the first real deploy
or quietly broken something after it. They are listed here because each one is
invisible from a green `validate`.

1. **The edge could not read the content bucket.** The S3 gateway endpoint was
   associated with the private and database route tables only, the edge runs in
   a public subnet, and every bucket policy refuses object access that does not
   arrive through the endpoint. The platform would have come up healthy and
   403'd every gated file. The public route table is associated now.
2. **The service roles could not read their own database secrets.** The secrets
   are encrypted with the RDS key; the roles were granted `kms:Decrypt` on the
   S3 key only. Every `GetSecretValue` at start-up would have failed. The API,
   worker and forum roles now hold `kms:Decrypt` on the RDS key.
3. **A core-only migration gate reset the forum's database passwords** to a
   literal that is in this repository. `10_runtime_logins.sql` altered every
   password unconditionally, and `migrate.sh` passed a placeholder for the ones
   the stage did not own. A password is now only set when the environment
   supplies one.
4. **RDS's exported logs had no retention.** RDS creates its own
   `postgresql` and `upgrade` log groups when they are missing, and the ones it
   creates never expire. Both are created here first, with a year.
5. **The parameter group could not be replaced.** A fixed name plus
   `create_before_destroy` fails on any change that replaces the group. It uses
   `name_prefix` now.
6. **The forum host had no instance alarm**, while the other three did.
7. **The hourly maintenance job would never have run.** The EventBridge
   schedule pointed its target at the SSM document's ARN. Scheduler invokes an
   API action, not a resource: for Systems Manager the target is the universal
   target `arn:aws:scheduler:::aws-sdk:ssm:sendCommand`, and the document name
   belongs in the input. As written, the schedule fires and calls nothing, and
   no alarm covers a schedule that never succeeds.

## What the 2026-12-23 pilot found

A pilot stack was applied on a test account, the migration gate was run on both
databases, and a toy service was served through it. It was destroyed
afterwards. The four defects that stopped the run are fixed here, and so are two
of the three gaps it hit:

- the gate document shipped with CRLF line endings and died with exit 127
  before its first line. `.gitattributes` pins `*.sh`, `*.sql` and `*.tftpl` to
  LF, and the documents are built from LF content.
- the gate read host and port out of the RDS master secret, which carries only a
  username and a password.
- Postgres 16 needs `ADMIN OPTION` to hand out a role, so the bootstrap grants
  it.
- nothing made the migration role the owner of the database, so `dbmate up`
  failed. The bootstrap sets the owner of both databases.
- Docker and the registry login are installed at first boot, and the worker can
  read the secrets the gate needs.

Still open: there is no migrations image and no Dockerfile in this repository,
so the gate's prerequisite cannot be met from here. The whole record is in
`docs/updates/2026-12-23-pilot-run-findings.md`.

## Checks

Run from this directory:

```sh
./scripts/check.sh
```

Last run 2026-12-26, on Terraform 1.17.3 and AWS provider 6.75.0:

- `terraform fmt -check -recursive`: clean
- `terraform init -backend=false`: providers resolved, no AWS call
- `terraform validate`: valid
- module validate for all nine modules: valid

`tflint` was not installed on the machine that ran those checks. The last
recorded run is 2026-12-22, with the bundled ruleset, zero issues.

No plan and no apply were run against the tree in this state. Everything above
is a statement about what the code says, not about an account. The pilot of
2026-12-23 ran the tree as it was before the fixes listed above.

There is no `terraform plan` in that list on purpose: a plan reads the account.
The first plan is a step in `docs/deploy.md`, not a build check.
