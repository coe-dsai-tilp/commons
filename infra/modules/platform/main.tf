# Credentials the platform's own services present to each other.
#
# They are not a person's password and not a database login. docs/api-internal.md
# section 2 says one credential per calling service, created and rotated by
# Terraform, and that is what this module is for: the tokens live here instead
# of in a deployer's notes, and a rotation is an apply.
#
# No KMS key of its own. The database secrets are written under the RDS key and
# the buckets under the S3 key because those are the services that read them;
# this token is read by an instance role, and a secret under the AWS-managed
# aws/secretsmanager key needs no kms:Decrypt grant in any host policy.

# --- Forum callback token ---------------------------------------------------
#
# Core presents this to the forum on POST /internal/notes, the staff note
# written when a Run is rejected (docs/api-internal.md section 5), and the forum
# checks it on the way in. The application has a second setting,
# FORUM_SERVICE_TOKEN, for the forum's own calls to Core; they are separate
# credentials by design, and the forum reuses the service token for inbound
# callbacks only when this one is absent, with a warning.
resource "random_password" "forum_callback_token" {
  length  = 48
  special = false
}

resource "aws_secretsmanager_secret" "forum_callback_token" {
  name                    = "${var.name}/forum/callback-token"
  description             = "FORUM_CALLBACK_TOKEN: presented by Core on POST /internal/notes and checked by the forum"
  recovery_window_in_days = 7

  tags = var.tags
}

resource "aws_secretsmanager_secret_version" "forum_callback_token" {
  secret_id = aws_secretsmanager_secret.forum_callback_token.id

  secret_string = jsonencode({
    token = random_password.forum_callback_token.result
  })
}
