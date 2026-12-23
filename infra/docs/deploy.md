# Deploy runbook

Order matters. Everything below is written for someone who has not read the
Terraform.

## 0. Prerequisites

- Terraform 1.9 or later. This tree was checked with 1.17.3.
- AWS credentials for an account with permission to create everything in the
  tree. Not the root user.
- `aws` CLI v2, for the SSM calls.
- A container image for the application, carrying `dbmate`, `src/migrations/`,
  `src/forum/migrations/` and `src/bootstrap/`.

## 1. State

The tree ships with a local backend. Before a second person applies it, move
the state to S3. Add to `versions.tf`:

```hcl
backend "s3" {
  bucket       = "commons-tfstate-<account-id>"
  key          = "pilot/terraform.tfstate"
  region       = "ap-south-1"
  encrypt      = true
  use_lockfile = true
}
```

Then `terraform init -migrate-state`. The state holds the generated database
passwords in clear text, so the bucket needs to be private, versioned and
encrypted, and nothing else should write to it.

## 2. Variables

```sh
cp terraform.tfvars.example terraform.tfvars
```

Set at least `container_image`, `alert_email`, and check `edge_allow_cidrs`
against `https://www.cloudflare.com/ips-v4`.

`alert_email` has no default on purpose: every alarm in the tree publishes to
that topic, and a topic with no subscriber is an alarm nobody hears. After the
apply, open the subscription email SNS sends and confirm it. Until that is
confirmed, the topic exists and still notifies nobody.

## 3. Plan

```sh
terraform init
terraform plan -out pilot.tfplan
```

Read the plan. The things worth looking at:

- `aws_db_instance`: `multi_az`, `backup_retention_period`, `deletion_protection`
- `aws_s3_bucket_lifecycle_configuration`: the abort rule on each bucket
- `aws_scheduler_schedule`: the expression
- the two `aws_ssm_document` resources: the scripts are in the plan body

## 4. Apply

```sh
terraform apply pilot.tfplan
```

Takes about 15 to 20 minutes, almost all of it RDS.

## 5. The migration gate

The database exists but is empty. Run the gate before anything connects to it:

```sh
aws ssm send-command \
  --document-name "$(terraform output -raw migration_gate_document)" \
  --instance-ids "$(terraform output -json instance_ids | jq -r .worker)" \
  --parameters Stage=all,ImageUri=<image> \
  --query Command.CommandId --output text
```

Watch it:

```sh
aws ssm list-command-invocations --command-id <id> --details \
  --query 'CommandInvocations[0].CommandPlugins[0].Output' --output text
```

`Stage=all` runs the core gate and then the forum gate. Use `core` or `forum`
to run one.

**If the gate fails:** the new version must not be deployed. The database is
either untouched or half-way through an idempotent stage, so run it again after
fixing the cause. Do not roll a schema back; fix forward, which is the rule in
`docs/conduct-migrations.md`.

The first admin is created only if `platform_admin_oidc_subject` and
`platform_admin_email` are set, and only if no active admin exists. Clear both
afterwards: re-running the gate then changes nothing.

## 6. Services

The instances are up and empty. Deploying the image is outside this tree. What
each host needs when it starts:

| Host | Reads | Listens on |
|---|---|---|
| edge | nothing from Secrets Manager | 443, from Cloudflare's ranges only. Port 80 is closed: the certificate is issued by DNS-01 (decision D16) |
| api | `${name}/db/api` | 8080, from the edge only |
| worker | `${name}/db/worker` | nothing |
| forum | `${name}/db/forum_api` | 8081, from the edge only |

The non-secret configuration each host needs is already written to
`/etc/commons/platform.env` by the instance's user data.

Administration is SSM, and every session is logged to CloudWatch only when it
names the preferences document:

```sh
aws ssm start-session --target <instance-id> \
  --document-name $(terraform output -raw session_preferences_document)
```

Without `--document-name` the AWS-managed default is used and nothing is
recorded (decision D20).

## 7. Scheduled maintenance

The EventBridge schedule invokes the maintenance document every hour. To check
it ran:

```sh
aws ssm list-commands --filters Key=DocumentName,Values="$(terraform output -raw maintenance_document)"
```

To run it now:

```sh
aws ssm send-command \
  --document-name "$(terraform output -raw maintenance_document)" \
  --instance-ids "$(terraform output -json instance_ids | jq -r .worker)"
```

It is idempotent. Running it twice costs nothing.

## 8. Restore drill

Do this once, before relying on the RTO in decision D9.

1. Note the current time in UTC.
2. `aws rds describe-db-instances --db-instance-identifier <name>-db`
3. Restore to a new instance, to a point five minutes before the note:

```sh
aws rds restore-db-instance-to-point-in-time \
  --source-db-instance-identifier <name>-db \
  --target-db-instance-identifier <name>-db-drill \
  --restore-time 2026-12-21T05:00:00Z \
  --db-instance-class db.t4g.medium \
  --db-subnet-group-name <subnet group> \
  --vpc-security-group-ids <db security group>
```

4. Wait for `available`, then check the data: `SELECT count(*) FROM app_user;`
   and the newest `audit_event`.
5. Delete the drill instance.

The elapsed time from step 3 to step 4 is the RTO. Write it down.

## 9. Teardown

```sh
terraform destroy
```

This is refused while `db_deletion_protection = true`. Set it to false first,
on purpose, and know that the final snapshot is taken before the instance goes.

Order, if you destroy by hand: stop the services, run nothing, then destroy.
The buckets keep their objects unless `force_destroy` is set, which it is not.

## Reading the output

```sh
terraform output
```

- `database_endpoint`: private. Reachable only from the API, worker and forum
  security groups.
- `db_credentials_secret_arns`: one per login. Read the JSON; do not copy the
  password anywhere.
- `bucket_names`: four buckets, all private.
- `edge_public_ip`: point the edge provider's DNS at this address.
- `instance_ids`: for SSM. There is no SSH.

## The alarms

Three families, one alarm per metric:

| Alarm | What it means | Where the metric comes from |
|---|---|---|
| `<name>-<role>-disk-used` | root volume over `disk_used_percent_threshold` (85%) for 15 minutes, or the CloudWatch agent stopped publishing | the agent's `CWAgent` `disk_used_percent` |
| `<name>-<role>-<stream>-log-delivery` | no log events in that group for `log_delivery_alarm_hours` (24) | `AWS/Logs` `IncomingLogEvents` |
| `<name>-backup-age` | no dump for 90 minutes, or none ever reported | the dump script's `Commons/Backup` `BackupAgeSeconds` |

The backup-age alarm comes with the backup item; if that item is not merged,
that row is absent rather than broken.

List them after an apply:

```sh
aws cloudwatch describe-alarms --state-value ALARM \
  --query 'MetricAlarms[].AlarmName' --output table
```

Two things to expect on a fresh stack. The disk alarms go to INSUFFICIENT_DATA
and then ALARM if `enable_cloudwatch_agent` is on but the agent never started,
which is the alarm working. The log-delivery alarms fire after a day on a
platform nobody is using: that is the idle caveat in D22, not a broken host.
