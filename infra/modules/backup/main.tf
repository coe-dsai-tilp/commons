# The PostgreSQL dump path from decision D10a.
#
# Three things live here:
#
#   the passphrase   a Secrets Manager secret, because the dump is encrypted on
#                    the host before it is uploaded. The bucket's SSE-KMS
#                    protects the object at rest; it does not protect the file
#                    while it sits in /var/lib/commons waiting to be uploaded.
#   the install      one SSM document that writes the two scripts, the systemd
#                    units and their configuration onto the worker, then runs
#                    one dump. A document rather than user data because the
#                    deploy replaces the image over SSM on the running host and
#                    keeps /etc/commons/platform.env: nothing here needs the
#                    instance rebuilt, so nothing here belongs in user data.
#   the alarm        one backup-age alarm, and it is here rather than in compute
#                    because Harsh's answer of 2026-12-23 puts it with the
#                    backups. The disk alarm is in compute, the stopped-log
#                    alarm is in compute, and each metric has exactly one alarm.
#
# What this module does not own, because another module owns the resource:
#
#   the lifecycle rules   modules/storage, on the archive bucket it creates.
#                         The dump prefixes are passed to both modules from one
#                         root variable so they cannot drift.
#   the worker's grants   modules/compute/iam.tf. Putting them here would need
#                         the role name from compute while compute needs this
#                         module's secret, which is a dependency cycle.

resource "random_password" "dump_passphrase" {
  length  = 48
  special = false
}

resource "aws_secretsmanager_secret" "dump_passphrase" {
  name                    = "${var.name}/backup/dump-passphrase"
  description             = "Passphrase the PostgreSQL dump is encrypted with before it is uploaded. Rotating it means the older dumps need the old passphrase to be restored: see docs/backup-restore.md."
  kms_key_id              = var.kms_key_s3_arn
  recovery_window_in_days = 7

  tags = merge(var.tags, { Purpose = "database-dumps" })
}

resource "aws_secretsmanager_secret_version" "dump_passphrase" {
  secret_id     = aws_secretsmanager_secret.dump_passphrase.id
  secret_string = jsonencode({ passphrase = random_password.dump_passphrase.result })
}

# --- Backup age ------------------------------------------------------------

# One alarm, on one metric. The dump script publishes BackupAgeSeconds after
# every run, whether the run worked or not, computed from the newest object in
# the bucket rather than from the run itself: a run that keeps failing keeps
# publishing a growing age, which is the point.
#
# treat_missing_data = breaching is deliberate. If the timer stops, the script
# never runs, nothing is published, and the alarm fires on silence. The
# alternative, notBreaching, is the failure this alarm exists to catch: a
# backup that stopped and nobody noticed.
#
# Period 1800 matches the timer: one data point per period while it is healthy,
# so three missing periods mean ninety minutes without a dump.
resource "aws_cloudwatch_metric_alarm" "backup_age" {
  alarm_name          = "${var.name}-backup-age"
  alarm_description   = "The newest PostgreSQL dump is more than ${var.max_backup_age_minutes} minutes old, or no dump has been reported. On the worker: systemctl status commons-pg-backup; journalctl -u commons-pg-backup -n 100."
  namespace           = var.metric_namespace
  metric_name         = "BackupAgeSeconds"
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.max_backup_age_minutes * 60
  evaluation_periods  = 3
  period              = 1800
  unit                = "Seconds"
  treat_missing_data  = "breaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    Environment = var.name
  }

  tags = var.tags
}

# --- Install document ------------------------------------------------------

# The scripts travel inside the document, the way the migration gate's does, so
# there is no script bucket to protect and no download step that can fail
# halfway. They carry no environment values: everything they need is written to
# /etc/commons/backup.env by the same document, and the two secrets are read
# from Secrets Manager at run time.
resource "aws_ssm_document" "install" {
  name            = "${var.name}-backup-install"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "${var.name} PostgreSQL dump timer: scripts, systemd units, first run"

    mainSteps = [
      {
        action = "aws:runShellScript"
        name   = "installBackup"
        inputs = {
          # LF, always, for the reason the migration gate carries: a Windows
          # checkout that turns the shebang into "#!/bin/bash\r" dies with exit
          # 127 before the first line runs. See .gitattributes.
          runCommand = [replace(templatefile("${path.module}/scripts/install.sh.tftpl", {
            name                  = var.name
            region                = var.region
            bucket                = var.bucket_archive_id
            prefix                = var.db_backup_prefix
            database_secret       = var.database_url_secret_arn
            database_secret_field = var.database_url_secret_field
            passphrase_secret     = aws_secretsmanager_secret.dump_passphrase.arn
            metric_namespace      = var.metric_namespace
            keep_half_hourly      = var.keep_half_hourly
            keep_three_hourly     = var.keep_three_hourly
            keep_daily            = var.keep_daily
            keep_weekly           = var.keep_weekly
            keep_six_monthly      = var.keep_six_monthly
            env_script            = file("${path.module}/scripts/commons_pg_env.sh")
            backup_script         = file("${path.module}/scripts/pg_backup.sh")
            restore_script        = file("${path.module}/scripts/pg_restore.sh")
          }), "\r\n", "\n")]
          executionTimeout = "1800"
        }
      },
    ]
  })

  tags = var.tags
}
