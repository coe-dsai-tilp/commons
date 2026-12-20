output "endpoint" { value = aws_db_instance.this.address }
output "port" { value = aws_db_instance.this.port }
output "core_database_name" { value = aws_db_instance.this.db_name }
output "forum_database_name" { value = var.forum_database_name }
output "instance_identifier" { value = aws_db_instance.this.identifier }
output "kms_key_arn" { value = aws_kms_key.rds.arn }

output "secret_master_arn" {
  description = "RDS-managed master secret. Only the migration gate reads it."
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

output "secret_migrator_arn" { value = aws_secretsmanager_secret.login["migrator"].arn }
output "secret_api_arn" { value = aws_secretsmanager_secret.login["api"].arn }
output "secret_worker_arn" { value = aws_secretsmanager_secret.login["worker"].arn }
output "secret_forum_api_arn" { value = aws_secretsmanager_secret.login["forum_api"].arn }
output "secret_forum_worker_arn" { value = aws_secretsmanager_secret.login["forum_worker"].arn }

output "bootstrap_parameters" {
  description = "SSM parameter names holding the bootstrap SQL."
  value = {
    master = aws_ssm_parameter.bootstrap_master.name
    logins = aws_ssm_parameter.bootstrap_logins.name
    verify = aws_ssm_parameter.bootstrap_verify.name
  }
}
