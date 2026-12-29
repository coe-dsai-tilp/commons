# Deploy runbook

Order matters. Everything below is written for someone who has not read the
Terraform.

## 0. Prerequisites

- Terraform 1.9 or later. This tree was checked with 1.17.3.
- AWS credentials for an account with permission to create everything in the
  tree. Not the root user.
- `aws` CLI v2, for the SSM calls.
- A container image for the application, carrying `dbmate`, Core's migrations,
  `src/bootstrap/`, and the forum's migrations. The forum migrations are
  `coe-dsai-tilp/pgdb`'s `src/forum/migrations/`, not the copy under
  `src/forum/migrations/` in this repository: that copy stops at 2026-12-16 and
  pgdb's continues from a 2026-12-27 baseline, so the stale one builds a schema
  the forum service does not match. The gate's default path is
  `/app/pgdb/src/forum/migrations`; override `ForumMigrationsDir` if the image
  keeps them elsewhere.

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

Set at least `container_image`, and check `edge_allow_cidrs` against
`https://www.cloudflare.com/ips-v4`.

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

Both stages end with the same `20_verify.sql`. Roles are cluster-wide on the one
instance, so the file checks the four Core roles and the four forum roles
whichever database it is run against, and a forum login that is missing, cannot
log in, or sits outside its group now fails the gate instead of passing it and
failing on the forum host.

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
| api | `${name}/db/api`, `${name}/forum/callback-token` | 8080, from the edge and the forum |
| worker | `${name}/db/worker` | nothing |
| forum | `${name}/db/forum_api`, `${name}/db/forum_worker`, `${name}/forum/callback-token` | 8081, from the edge and the API |

The forum host runs two processes. The forum API (`cmd/forum` in the api
repository) listens on 8081 and reads `forum_api`. The forum worker
(`cmd/forum-worker`) listens on nothing, reads `forum_worker`, and takes its
erasure pool from that same login. That is why the forum host's role can read
both secrets and not only the API one.

The non-secret configuration each host needs is already written to
`/etc/commons/platform.env` by the instance's user data: the role, the region,
the buckets it may use, `APP_ENV=production`, and for the API and forum hosts
`FORUM_URL` and the name of the callback-token secret. Production is not
cosmetic: the application refuses `DEV_AUTH` only when `APP_ENV` is production,
so a staging value accepts an unsigned dev token.

### Settings this tree does not create

`platform.env` carries configuration, not credentials. These settings are
needed, and the deploy supplies them at start:

| Setting | Host | Why |
|---|---|---|
| `FORUM_S3_ACCESS_KEY`, `FORUM_S3_SECRET_KEY` | forum | The attachment store. `platform.env` sets the endpoint, bucket and region; the application reads all five together and refuses a partial set, so a forum host without the credential pair does not start. To run without attachments, remove the three `FORUM_S3_*` lines from `platform.env` |
| `FORUM_SERVICE_TOKEN` | forum | The forum's own credential for its calls to Core (`docs/api-internal.md` section 1). A separate credential from the callback token |
| `SERVICE_TOKENS` | api | Core's allow-list of those credentials, as `name=token` pairs. Unset, every internal call is refused |
| `CORE_URL` | forum | Where the forum calls Core. Not in `platform.env`: the forum's user data would then need the API instance's address while the API's needs the forum's, and Terraform refuses that dependency cycle (decision D24) |
| `CONTENT_TOKEN_SECRET`, `CURSOR_SECRET` | api, edge, forum | Required once `APP_ENV=production`. `CURSOR_SECRET` must be at least 32 characters |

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
- `bucket_names`: six buckets, all private.
- `edge_public_ip`: point the edge provider's DNS at this address.
- `instance_ids`: for SSM. There is no SSH.
