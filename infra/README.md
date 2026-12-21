# commons infrastructure

Terraform for the course platform described in `coe-dsai-tilp/commons`. It
provisions what the design says exists: a private VPC in ap-south-1, PostgreSQL
with point-in-time recovery, four private buckets with lifecycle rules, the job
queue, four hosts, the IAM roles each one runs under, the secrets, and the two
scheduled jobs the design assumed somebody had written.

Nothing here has been applied. There are no AWS calls in this tree, no state
file, and no account id baked in. `terraform validate` and `tflint` pass; see
Checks at the bottom.

## What it creates

| Layer | Resources |
|---|---|
| Network | VPC, two public subnets for the edge, two private subnets for the API, workers and forum, two isolated database subnets with no route to the internet, one NAT gateway, S3 gateway endpoint, flow logs to CloudWatch |
| Database | RDS PostgreSQL 16, single instance, two databases (`commons`, `forum`), a parameter group pinned to `Asia/Kolkata`, 7-day PITR, enhanced monitoring, performance insights, alarms |
| Storage | `uploads`, `content`, `forum`, `archive` buckets. All private, all SSE-KMS, all refusing object access from outside the VPC endpoint. Incomplete multipart uploads abort after 7 days |
| Queue | One standard queue plus a dead-letter queue, long polling, alarms on depth and age |
| Compute | Edge (nginx or Caddy, public subnet, Elastic IP), API, worker, forum. No key pair, no SSH, SSM only. IMDSv2 required, encrypted root volumes |
| IAM | One role and one instance profile per service, least privilege: the edge can only read content, the API can only write uploads, the worker can read uploads and write content |
| Secrets | One Secrets Manager secret per database login, plus the RDS-managed master secret. Nothing is committed and nothing appears in state in clear text except the generated passwords, which is why state is a secret |
| Jobs | Two SSM documents: the migration gate, and the hourly maintenance task. One EventBridge schedule invokes maintenance |

## Layout

```
.
├── main.tf                  module wiring
├── variables.tf             every environment value, with the pilot default
├── terraform.tfvars.example copy, edit, apply
├── modules/
│   ├── network/             VPC, subnets, routing, endpoints, security groups, flow logs
│   ├── storage/             buckets, lifecycle, policies, KMS key
│   ├── database/            RDS, parameter group, secrets, bootstrap SQL, alarms
│   ├── queue/               SQS and its dead-letter queue
│   ├── compute/             IAM, instances, Elastic IP
│   └── maintenance/         SSM documents and the hourly schedule
├── docs/
│   ├── decisions.md         every default the design left open, and why
│   ├── deploy.md            the runbook: first apply, gate, restore, teardown
│   ├── review-findings.md   which review findings this closes
│   └── rbac-consistency.md  how the database roles match the rbac repository
└── scripts/check.sh         fmt, validate, module validate, tflint
```

## Before the first apply

1. Read `docs/decisions.md`. Ten things are decided by default there, and four
   of them cost money or change the security posture.
2. Move the state to S3. The local backend is for a first look; two people
   applying the same tree with local state will fight. `docs/deploy.md` has the
   backend block.
3. Set `container_image` to the application image. The migration gate refuses
   to run without one, because the image carries `dbmate` and the migrations.
4. Check the Cloudflare ranges in `edge_allow_cidrs`. The default list is
   current but it changes.
5. Confirm `aws_region`. `ap-south-1` is a frozen decision in the design, not a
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
  edge can move to another provider. That is an nginx or Caddy step on the
  instance, not a Terraform resource.
- **No deploy pipeline.** The gate exists; nothing calls it automatically yet.
- **No connection pooler.** `docs/rbac-consistency.md` records where pgbouncer
  belongs and why it is not here.
- **No application.** This tree makes a place for the API and the workers. It
  does not install them: the image is deployed separately, and until it is,
  the instances run nothing.

## Checks

Run from this directory:

```sh
./scripts/check.sh
```

Last run, on Terraform 1.17.3 and the AWS provider 6.x:

- `terraform fmt -check -recursive`: clean
- `terraform init -backend=false`: providers resolved, no AWS call
- `terraform validate`: valid
- module validate for all seven modules: valid
- `tflint --recursive` with the bundled ruleset: 0 issues

There is no `terraform plan` in that list on purpose: a plan reads the account.
The first plan is a step in `docs/deploy.md`, not a build check.
