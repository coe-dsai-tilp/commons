# Two SSM documents. Neither is a schedule: one is the migration gate, which a
# deploy runs before it deploys, and one is the hourly maintenance task.
#
# The scripts travel inside the document, so there is no script bucket to
# protect and no download step that can fail halfway.

resource "aws_ssm_document" "migrate" {
  name            = "${var.name}-migrate"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "${var.name} migration gate: roles, dbmate up, first admin, verify"

    parameters = {
      Stage = {
        type          = "String"
        default       = "core"
        allowedValues = ["core", "forum", "all"]
        description   = "Which database to gate."
      }
      ImageUri = {
        type        = "String"
        default     = var.container_image == "" ? "REPLACE_ME" : var.container_image
        description = "Image carrying dbmate, the migrations and src/bootstrap."
      }
      ImageWorkdir = {
        type        = "String"
        default     = var.image_workdir
        description = "Where the image keeps the repository."
      }
      CoreMigrationsDir = {
        type        = "String"
        default     = var.core_migrations_dir
        description = "Core migrations inside the image."
      }
      ForumMigrationsDir = {
        type        = "String"
        default     = var.forum_migrations_dir
        description = "Forum migrations inside the image."
      }
      CoreDatabase = {
        type    = "String"
        default = var.core_database
      }
      ForumDatabase = {
        type    = "String"
        default = var.forum_database
      }
      MasterSecretArn = {
        type    = "String"
        default = var.master_secret_arn
      }
      MigratorSecretArn = {
        type    = "String"
        default = var.migrator_secret_arn
      }
      ApiSecretArn = {
        type    = "String"
        default = var.api_secret_arn
      }
      WorkerSecretArn = {
        type    = "String"
        default = var.worker_secret_arn
      }
      ForumApiSecretArn = {
        type    = "String"
        default = var.forum_api_secret_arn
      }
      ForumWorkerSecretArn = {
        type    = "String"
        default = var.forum_worker_secret_arn
      }
      ParameterPrefix = {
        type        = "String"
        default     = "/${var.name}/bootstrap"
        description = "SSM parameters holding the bootstrap SQL."
      }
      AdminOidcSubject = {
        type    = "String"
        default = var.admin_oidc_subject
      }
      AdminEmail = {
        type    = "String"
        default = var.admin_email
      }
    }

    mainSteps = [
      {
        action = "aws:runShellScript"
        name   = "migrationGate"
        inputs = {
          # LF, always. The host runs this as a shell script, so the newlines are
          # not cosmetic: with CRLF the shebang is "#!/bin/bash\r", which the
          # kernel reads as an interpreter that does not exist, and the run dies
          # with exit 127 before the first line of the script. .gitattributes
          # pins the file to LF in every checkout; this strips a stray CR from a
          # checkout that predates it, so what runs on the host cannot depend on
          # the machine that applied the stack.
          runCommand = [replace(file("${path.module}/scripts/migrate.sh"), "\r\n", "\n")]
        }
      },
    ]
  })

  tags = var.tags
}

resource "aws_ssm_document" "maintenance" {
  name            = "${var.name}-maintenance"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "${var.name} hourly maintenance: cleanup, audit partitions, is_minor, forum retention"

    parameters = {
      MigratorSecretArn = {
        type    = "String"
        default = var.migrator_secret_arn
      }
      CoreDatabase = {
        type    = "String"
        default = var.core_database
      }
      ForumDatabase = {
        type    = "String"
        default = var.forum_database
      }
      RunForum = {
        type    = "String"
        default = var.enable_forum ? "true" : "false"
      }
    }

    mainSteps = [
      {
        action = "aws:runShellScript"
        name   = "maintenance"
        inputs = {
          # LF for the same reason as the gate above.
          runCommand       = [replace(file("${path.module}/scripts/maintenance.sh"), "\r\n", "\n")]
          executionTimeout = "600"
          workingDirectory = "/var/lib/commons"
        }
      },
    ]
  })

  tags = var.tags
}
