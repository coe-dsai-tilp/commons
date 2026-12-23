output "install_document_name" {
  description = "SSM document that installs the dump timer on the worker. Run it once after the first apply, and again after any change to this module."
  value       = aws_ssm_document.install.name
}

output "backup_age_alarm_name" {
  description = "The one backup-age alarm. It is in this module, not in compute, so there is one alarm per metric."
  value       = aws_cloudwatch_metric_alarm.backup_age.alarm_name
}

output "dump_passphrase_secret_arn" {
  description = "Secret holding the passphrase the dump is encrypted with before it leaves the host. The worker role reads it; nothing else does."
  value       = aws_secretsmanager_secret.dump_passphrase.arn
}

output "dump_prefix" {
  description = "Where the dumps live in the archive bucket: <prefix>/rotating/<tier>/ for the four rotating tiers and <prefix>/six-monthly/ for the Deep Archive copies."
  value       = var.db_backup_prefix
}
