# Infrastructure handover

For whoever picks up `infra/` next: a person, or an agent. It says what the
tree provisions, what has actually been run, how to plan and apply it, what
still blocks a first apply, what it costs, and which teardown steps leave money
running.

The release this belongs to is `0.1.0`; see `../CHANGELOG.md`. The design record
is `docs/decisions.md`, and the step-by-step runbook is `docs/deploy.md`. This
file is the short version and the parts a runbook does not say.

## What it provisions

One stack, in `ap-south-1`, named `<project>-<environment>` (`commons-pilot` by
default):

| Layer | What you get |
|---|---|
| Network | VPC `10.20.0.0/16`, two AZs, two public subnets, two private subnets, two isolated database subnets, one NAT gateway, an S3 gateway endpoint, VPC flow logs for a year, one security group per role |
| Database | RDS PostgreSQL 16, `db.t4g.medium`, 100 GB gp3 growing to 500 GB, single-AZ, seven days of point-in-time recovery, parameter group on `Asia/Kolkata`, enhanced monitoring, Performance Insights, six Secrets Manager entries |
| Storage | Six private buckets: `uploads`, `content`, `forum`, `archive` on one KMS key, `access-logs` and `logpush` on SSE-S3. Lifecycle everywhere, seven years for the archive |
| Queue | One SQS queue, one dead-letter queue, alarms on depth and age |
| Compute | Four Amazon Linux 2023 hosts: edge, api, worker, forum. No key pair, no SSH, SSM only. One IAM role and instance profile per host, an Elastic IP on the edge, 30 GB encrypted gp3 root volumes, IMDSv2 required |
| Registry | One ECR repository, `${name}/app`, immutable tags, scan on push |
| Logs | A CloudWatch log group per stream, a year each: nginx access and error on the edge, app and cloud-init on every host, plus the SSM session group and the flow-log group |
| Jobs | Two SSM documents (migration gate, hourly maintenance) and one EventBridge Scheduler schedule that invokes maintenance hourly |
| Alarms | One SNS topic, RDS alarms, queue alarms, an instance alarm per host |

Nothing installs the application. The hosts come up with Docker, the registry
login, the CloudWatch agent and `/etc/commons/platform.env`, and nothing else.

## The shape of the network

- Public subnets hold the edge only. It has the Elastic IP and accepts 443 from
  Cloudflare's published ranges. Port 80 is closed by default: the certificate
  is issued by DNS-01, so nothing needs port 80 (D16).
- Private subnets hold api, worker and forum. They reach the internet only
  through the NAT gateway, and S3 only through the gateway endpoint.
- Database subnets have no route to the internet at all.
- Egress is explicit per group and nothing else is allowed (D19): the edge to
  the API on 8080 and the forum on 8081; api, worker and forum to the database
  group on 5432; 443 to the S3 prefix list; 443 through the NAT for SSM,
  Secrets Manager, SQS, CloudWatch, KMS, the identity broker, the CA and package
  updates; DNS to the VPC resolver. The forum also calls the API on 8080, and
  the API and the worker call the forum on 8081.
- One NAT gateway (D6). An AZ failure takes outbound traffic with it, including
  SSM, so the private hosts become unreachable at the moment you need them. Set
  `single_nat_gateway = false` before anything real.

## The modules

| Module | Files | What it owns |
|---|---|---|
| `alerts` | `main.tf`, `variables.tf`, `outputs.tf` | The SNS topic alarms publish to |
| `network` | `main.tf`, `outputs.tf`, `variables.tf` | VPC, subnets, routing, NAT, endpoint, security groups and their rules, flow logs |
| `storage` | `main.tf`, `outputs.tf`, `variables.tf` | The six buckets, the KMS key, policies, lifecycle |
| `database` | `main.tf`, `secrets.tf`, `variables.tf`, `sql/` | RDS, parameter group, log groups, secrets, bootstrap and verification SQL, alarms |
| `queue` | `main.tf`, `outputs.tf`, `variables.tf` | The queue and its dead-letter queue |
| `registry` | `main.tf`, `outputs.tf`, `variables.tf`, `versions.tf` | The ECR repository |
| `compute` | `iam.tf`, `main.tf`, `user_data.sh.tftpl`, `outputs.tf`, `variables.tf` | Roles, instances, Elastic IP, first-boot script, SSM session logging |
| `maintenance` | `documents.tf`, `schedules.tf`, `scripts/` | The migration gate, the maintenance document, the schedule |

The root `main.tf` only wires them. `variables.tf` carries every environment
value with the pilot default, and `terraform.tfvars.example` is the file to
copy.

## What has actually been run

| Date | What | Result |
|---|---|---|
| 2026-12-20 | The tree was written and pushed | 24 commits, validate on the root and every module |
| 2026-12-21 | Audit answers, and the fixes they needed | Egress, log buckets, ECR module, session logging, content read removed from the API role |
| 2026-12-22 | Seven deployment defects fixed | Listed in `../CHANGELOG.md` and in `README.md` |
| 2026-12-23 | A pilot stack applied on a test account | Apply clean, gate passed on both databases, a toy Go service and SvelteKit UI served a row from Postgres, then destroyed. Four defects found, all fixed afterwards. See `docs/updates/2026-12-23-pilot-run-findings.md` |
| 2026-12-26 | `fmt`, `init -backend=false`, `validate`, eight module validates | Clean and valid, Terraform 1.17.3, AWS provider 6.75.0. `tflint` not run that day |

What that means, plainly: **the tree as it stands has not been applied.** The
pilot ran the tree as it was on 2026-12-23, found four defects, and the fixes
for them came after. They are reviewed and validated, not proven by a run.

Still unproven, and worth being the first thing a new pilot does:

- A fresh apply of this exact tree, then the migration gate with `Stage=all`.
- The edge serving anything. No proxy is installed on it yet.
- The CloudWatch agent actually shipping logs, which the pilot did not check.
- A restore from a point in time. The drill is in `docs/deploy.md`, section 8,
  and it has not been run.

## How to plan and apply

From `infra/`:

```sh
cp terraform.tfvars.example terraform.tfvars
# set container_image, check edge_allow_cidrs against https://www.cloudflare.com/ips-v4

terraform init
terraform plan -out pilot.tfplan     # read it; nothing exists yet
terraform apply pilot.tfplan
terraform output
```

The apply takes about 15 to 20 minutes, almost all of it RDS.

Then the migration gate, before anything connects to the database:

```sh
aws ssm send-command \
  --document-name "$(terraform output -raw migration_gate_document)" \
  --instance-ids "$(terraform output -json instance_ids | jq -r .worker)" \
  --parameters Stage=all,ImageUri=<repository-url>:<commit>
```

Watch it with `aws ssm list-command-invocations --command-id <id> --details`. A
failed gate means the new version must not be deployed. Fix forward; do not roll
a schema back.

Administration is SSM only, and a session is logged only when it names the
preferences document:

```sh
aws ssm start-session --target <instance-id> \
  --document-name "$(terraform output -raw session_preferences_document)"
```

Without `--document-name` the AWS-managed default is used and nothing is
recorded.

Before a second person applies this tree, move the state to S3. The block is in
`docs/deploy.md`, section 1. The state holds the generated database passwords in
clear text.

## What still blocks a first apply

1. **No image.** There is no application image and no migrations image or
   Dockerfile in the repository, so the gate cannot pull what it needs. Who
   builds and pushes the image is open (the second half of Q7, D23).
2. **No proxy on the edge.** Nothing installs nginx, and who writes its
   configuration is open (Q1).
3. **The identity broker has no home** (Q6). The API expects to fetch signing
   keys from somewhere.
4. **Archive object lock is undecided** (Q11). It has to be decided before the
   first object is written to `archive`, because it cannot be turned on later.
5. **Cloudflare ownership is open** (Q12). DNS, WAF, rate limits, cache rules
   and the Logpush role are manual until someone owns the zone.
6. **Single points of failure are accepted by default, not by decision** (Q8,
   Q9): one NAT, one host per role, Multi-AZ off.
7. **Metadata hop limit** is 2 on every host (X13). One is enough until
   something runs in a container on the host, and it is not decided.
8. **The state backend is local.** Fine for one person, wrong for two.

`edge_allow_cidrs` ships with a list of Cloudflare's ranges. Refresh them from
`https://www.cloudflare.com/ips-v4` before an apply that matters.

## What it costs

List prices, `ap-south-1`, on demand, USD, from the AWS price list files for
that region (`pricing.us-east-1.amazonaws.com/offers/v1.0/aws/<service>/current/ap-south-1/index.csv`),
checked on 2026-12-26. 730 hours in a month. No tax, no credits, no savings
plans.

| Item | Basis | Per month |
|---|---|---|
| Three `t4g.small` (edge, api, forum) | 3 x 730 h x $0.0112 | $24.53 |
| One `t4g.medium` (worker) | 730 h x $0.0224 | $16.35 |
| EBS, four 30 GB gp3 roots | 120 GB x $0.0912 | $10.94 |
| RDS `db.t4g.medium`, PostgreSQL, single-AZ | 730 h x $0.084 | $61.32 |
| RDS storage, 100 GB gp3 | 100 GB x $0.131 | $13.10 |
| NAT gateway | 730 h x $0.056 | $40.88 |
| NAT data processed, 50 GB assumed | 50 GB x $0.056 | $2.80 |
| S3 Standard, 100 GB assumed | 100 GB x $0.025 | $2.50 |
| ECR, 5 GB assumed | 5 GB x $0.10 | $0.50 |
| Secrets Manager, six secrets | 6 x $0.40 | $2.40 |
| **Total** | | **about $175 a month** |

That is about **$5.80 a day**. Rounded up, budget $6 a day.

Not in that figure, because they depend on use or were not checked that day:

- **CloudWatch Logs**: $0.67 per GB ingested, $0.03 per GB-month stored. Four
  hosts shipping nginx, application and cloud-init logs for a year is the line
  that can run away, and the log volume has never been measured.
- **KMS**: two customer-managed keys. Small, and I did not pull the price for
  them on 2026-12-26.
- **RDS backups** beyond the free allocation: $0.095 per GB-month. Seven days
  of retention is normally inside it.
- **Data transfer** out of the edge to Cloudflare, and S3 requests.
- **SQS, SNS, SSM, Scheduler**: cents at pilot size.

Three things move the number most: `db_multi_az = true` roughly doubles the
database line, `single_nat_gateway = false` adds a second NAT at $40.88 a month,
and RDS storage autoscaling to 500 GB adds up to $52.40 a month at the top end.

Stopping the instances does not stop the bill. RDS, the NAT gateway, the Elastic
IP, the secrets and the keys bill whether or not anything is serving.

## Teardown traps

`terraform destroy` is not enough on its own, and a destroy that fails partway
leaves the expensive pieces running.

1. **`db_deletion_protection = true` blocks the destroy.** Set it to `false` and
   apply that change first, on purpose.
2. **The final snapshot stays.** `skip_final_snapshot = false`, so deleting the
   database leaves a snapshot that keeps billing at $0.095 per GB-month until
   somebody deletes it by hand.
3. **Buckets have no `force_destroy`.** A destroy fails while any object exists
   in `uploads`, `content`, `forum`, `archive`, `access-logs` or `logpush`.
   Empty them first, or the destroy stops and everything else stays up.
4. **ECR has `force_delete = false`.** A repository holding images cannot be
   destroyed. Delete the images first.
5. **The KMS keys wait 30 days** (`deletion_window_in_days = 30`). After a
   destroy the keys are pending deletion, unusable, and still billed. Re-applying
   inside that window is a problem.
6. **A failed destroy leaves the hourly charges running**: the NAT gateway at
   $0.056 an hour, the RDS instance, the Elastic IP. Check `terraform state
   list` against the console after any failed destroy.
7. **The Elastic IP bills when it is not attached.** If an instance is
   terminated outside Terraform, the address stays allocated.
8. **Destroy order.** RDS blocks the destroy, and buckets and ECR block it too.
   Empty the buckets, delete the images, turn off deletion protection, then
   destroy.

The pilot's own record says the stack was destroyed afterwards, and that
`terraform destroy` does not remove everything. It does not list what was left,
so check Billing for RDS snapshots, ECR storage and leftover log groups after
any pilot.

## Where the detail is

| Question | File |
|---|---|
| Why is the database RDS, why one NAT, why is port 80 closed | `docs/decisions.md` (D1 to D23) |
| How to apply, run the gate, restore, tear down | `docs/deploy.md` |
| What the audit found and what was answered | `../archive/docs/infra-audit-log.md` |
| What the pilot broke | `docs/updates/2026-12-23-pilot-run-findings.md` |
| Which review findings this closes | `docs/review-findings.md` |
| How the database roles match the rbac repository | `docs/rbac-consistency.md` |
| What changed in this release | `../CHANGELOG.md` |
