# One login per service, one secret per login.
#
# Nothing here is a person's password and nothing is committed: the random
# provider makes the value, Secrets Manager keeps it, and the bootstrap SQL
# reads it from the environment on the instance. The URL is stored beside the
# password so a service reads one secret, not five fields.

locals {
  logins = {
    api = {
      username = "commons_api"
      database = var.core_database_name
    }
    worker = {
      username = "commons_worker_login"
      database = var.core_database_name
    }
    forum_api = {
      username = "forum_api"
      database = var.forum_database_name
    }
    forum_worker = {
      username = "forum_worker_login"
      database = var.forum_database_name
    }
    migrator = {
      username = "commons_migrator"
      database = var.core_database_name
    }
  }

  # No URL-reserved characters: the password goes into a connection string.
  login_passwords = {
    for k in keys(local.logins) : k => random_password.login[k].result
  }
}

resource "random_password" "login" {
  for_each = local.logins

  length  = 40
  special = false
}

resource "aws_secretsmanager_secret" "login" {
  for_each = local.logins

  name                    = "${var.name}/db/${each.key}"
  description             = "PostgreSQL login ${each.value.username} for ${each.key}"
  kms_key_id              = aws_kms_key.rds.arn
  recovery_window_in_days = 7

  tags = var.tags
}

resource "aws_secretsmanager_secret_version" "login" {
  for_each = local.logins

  secret_id = aws_secretsmanager_secret.login[each.key].id

  secret_string = jsonencode({
    username = each.value.username
    password = local.login_passwords[each.key]
    host     = aws_db_instance.this.address
    port     = aws_db_instance.this.port
    dbname   = each.value.database
    url      = "postgres://${each.value.username}:${local.login_passwords[each.key]}@${aws_db_instance.this.address}:${aws_db_instance.this.port}/${each.value.database}?sslmode=require"
  })
}

# --- Bootstrap SQL as parameters -------------------------------------------
#
# The migration gate runs on an instance that has no copy of this repository,
# so the SQL it needs travels as SSM parameters. No secret is inside them: the
# passwords are read from Secrets Manager at run time.

resource "aws_ssm_parameter" "bootstrap_master" {
  name        = "/${var.name}/bootstrap/00_master_bootstrap.sql"
  description = "Creates commons_migrator, the group roles and the forum database"
  type        = "String"
  value       = file("${path.module}/sql/00_master_bootstrap.sql")

  tags = var.tags
}

resource "aws_ssm_parameter" "bootstrap_logins" {
  name        = "/${var.name}/bootstrap/10_runtime_logins.sql"
  description = "Creates the four service logins and their group memberships"
  type        = "String"
  value       = file("${path.module}/sql/10_runtime_logins.sql")

  tags = var.tags
}

resource "aws_ssm_parameter" "bootstrap_verify" {
  name        = "/${var.name}/bootstrap/20_verify.sql"
  description = "Read-only role check the migration gate runs at the end"
  type        = "String"
  value       = file("${path.module}/sql/20_verify.sql")

  tags = var.tags
}
