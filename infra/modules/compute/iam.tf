# One role per service, one instance profile per role. The role is the whole
# permission model on the AWS side: the API can write uploads, the workers can
# read them and write content, the edge can only read content, and the forum
# can only touch its own bucket.

data "aws_iam_policy_document" "assume_ec2" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

locals {
  common_managed_policies = [
    "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
    "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy",
  ]

  services = {
    edge   = { description = "Reverse proxy and content host" }
    api    = { description = "Core API" }
    worker = { description = "Workers: revision builds, purges, erasure" }
    forum  = { description = "Forum service" }
  }
}

resource "aws_iam_role" "service" {
  for_each = local.services

  name               = "${var.name}-${each.key}"
  description        = each.value.description
  assume_role_policy = data.aws_iam_policy_document.assume_ec2.json

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "common" {
  for_each = {
    for pair in setproduct(keys(local.services), local.common_managed_policies) :
    "${pair[0]}-${basename(pair[1])}" => { role = pair[0], policy = pair[1] }
  }

  role       = aws_iam_role.service[each.value.role].name
  policy_arn = each.value.policy
}

resource "aws_iam_instance_profile" "service" {
  for_each = local.services

  name = "${var.name}-${each.key}"
  role = aws_iam_role.service[each.key].name

  tags = var.tags
}

# --- Image pull ------------------------------------------------------------

# Q7: the image lives in ECR (modules/registry). Every host pulls with its own
# instance role, so a host that is replaced can start without anyone copying a
# tarball onto it. ecr:GetAuthorizationToken is account-wide by design and
# cannot be narrowed; the layer actions are limited to the one repository.
data "aws_iam_policy_document" "pull_image" {
  statement {
    sid       = "GetEcrToken"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid    = "PullImageLayers"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
    ]
    resources = [var.ecr_repository_arn]
  }
}

resource "aws_iam_role_policy" "pull_image" {
  for_each = local.services

  name   = "pull-image"
  role   = aws_iam_role.service[each.key].id
  policy = data.aws_iam_policy_document.pull_image.json
}

# --- Edge ------------------------------------------------------------------

# The edge reads content and nothing else. It cannot write a byte, which is
# what stops a compromised proxy from changing what learners see.
data "aws_iam_policy_document" "edge" {
  statement {
    sid       = "ReadContent"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:GetObjectVersion"]
    resources = ["${var.bucket_content_arn}/*"]
  }

  statement {
    sid       = "ListContent"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.bucket_content_arn]
  }

  statement {
    sid       = "Decrypt"
    effect    = "Allow"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [var.kms_key_s3_arn]
  }
}

resource "aws_iam_role_policy" "edge" {
  name   = "content-read"
  role   = aws_iam_role.service["edge"].id
  policy = data.aws_iam_policy_document.edge.json
}

# --- API -------------------------------------------------------------------

# The API receives a ZIP in parts and writes it to the uploads bucket. It never
# reads content bytes: it returns an S3 key and lets the content host stream.
data "aws_iam_policy_document" "api" {
  statement {
    sid       = "WriteUploads"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"]
    resources = ["${var.bucket_uploads_arn}/*"]
  }

  statement {
    sid       = "ReadUploadsBucket"
    effect    = "Allow"
    actions   = ["s3:ListBucket", "s3:ListBucketMultipartUploads"]
    resources = [var.bucket_uploads_arn]
  }

  # Finding X8: this used to grant s3:GetObject on the whole content bucket,
  # which contradicted the line above and let a compromised API read gated
  # course files. docs/architecture.md says the API returns the S3 key and never
  # reads the bytes, and nothing in docs/api-internal.md gives the API a content
  # read. So it lists keys and nothing more. If the API turns out to need a
  # HeadObject existence check, that needs s3:GetObject on the single prefix it
  # checks, not on the bucket.
  statement {
    sid       = "ListContentKeys"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.bucket_content_arn]
  }

  statement {
    sid       = "SendJobs"
    effect    = "Allow"
    actions   = ["sqs:SendMessage", "sqs:GetQueueAttributes", "sqs:GetQueueUrl"]
    resources = [var.queue_arn]
  }

  statement {
    sid       = "ReadOwnSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.secret_api_arn]
  }

  statement {
    sid       = "Decrypt"
    effect    = "Allow"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [var.kms_key_s3_arn]
  }

  # The database secrets are encrypted with the RDS key, not the S3 key, so a
  # grant on the S3 key alone does not let this role read them: Secrets Manager
  # decrypts with the key the secret was written under. Without this statement
  # every GetSecretValue in modules/database/secrets.tf fails at start-up.
  statement {
    sid       = "DecryptDatabaseSecret"
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [var.kms_key_rds_arn]
  }
}

resource "aws_iam_role_policy" "api" {
  name   = "api"
  role   = aws_iam_role.service["api"].id
  policy = data.aws_iam_policy_document.api.json
}

# --- Worker ----------------------------------------------------------------

# The worker reads the uploaded ZIP, builds the revision, writes the content
# bucket, and runs the migration gate, so it holds the migrator secret as well
# as its own. Nothing else does.
data "aws_iam_policy_document" "worker" {
  statement {
    sid    = "ReadUploads"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:ListBucket",
      "s3:ListBucketMultipartUploads",
      "s3:ListMultipartUploadParts",
      "s3:AbortMultipartUpload",
    ]
    resources = [var.bucket_uploads_arn, "${var.bucket_uploads_arn}/*"]
  }

  statement {
    sid       = "WriteContent"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:DeleteObject", "s3:GetObject"]
    resources = ["${var.bucket_content_arn}/*"]
  }

  statement {
    sid       = "ListContent"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.bucket_content_arn]
  }

  statement {
    sid       = "WriteForumAttachments"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:DeleteObject", "s3:GetObject"]
    resources = ["${var.bucket_forum_arn}/*"]
  }

  # D10a: the dump timer runs on this host, so this is where the dump is
  # written, listed and pruned. PutObject alone (what stood here) let the dump
  # be written and never pruned: the rotation in D10a needs to see the objects
  # it is rotating, and to delete the ones past their tier's count.
  #
  # Scoped to the dump prefix, not the bucket: the worker still cannot list or
  # delete anything else in the archive, and GetObject is there because a
  # restore drill reads a dump back from the same host.
  statement {
    sid       = "ArchiveBackups"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject"]
    resources = ["${var.bucket_archive_arn}/${var.db_backup_prefix}/*"]
  }

  # Listing is a bucket-level action, so the prefix goes in the condition
  # instead: ListObjectsV2 under db-backups/ and nowhere else.
  statement {
    sid       = "ListArchiveBackups"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.bucket_archive_arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${var.db_backup_prefix}/*"]
    }
  }

  statement {
    sid    = "ConsumeJobs"
    effect = "Allow"
    actions = [
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage",
      "sqs:ChangeMessageVisibility",
      "sqs:GetQueueAttributes",
      "sqs:GetQueueUrl",
    ]
    resources = [var.queue_arn]
  }

  statement {
    sid       = "ReadOwnSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.secret_worker_arn]
  }

  # The dump script encrypts with this passphrase before it uploads, and the
  # restore script decrypts with it. Both run on this host, so this role reads
  # it and nothing else does.
  statement {
    sid       = "ReadBackupPassphrase"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.secret_backup_passphrase_arn]
  }

  # The migration gate runs here, before a new version is deployed.
  statement {
    sid       = "ReadMigratorSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.secret_migrator_arn]
  }

  # The gate reads four more secrets than the worker does, and without them a
  # fresh apply stops at its first get_secret: the RDS master login, because the
  # bootstrap runs as the master user; the api login and both forum logins,
  # because the logins stage sets their passwords. Nothing else on the host
  # reads them.
  statement {
    sid     = "ReadGateSecrets"
    effect  = "Allow"
    actions = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [
      var.secret_master_arn,
      var.secret_api_arn,
      var.secret_forum_api_arn,
      var.secret_forum_worker_arn,
    ]
  }

  statement {
    sid       = "Decrypt"
    effect    = "Allow"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [var.kms_key_s3_arn]
  }

  # The database secrets are encrypted with the RDS key, not the S3 key, so a
  # grant on the S3 key alone does not let this role read them: Secrets Manager
  # decrypts with the key the secret was written under. Without this statement
  # every GetSecretValue in modules/database/secrets.tf fails at start-up.
  statement {
    sid       = "DecryptDatabaseSecret"
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [var.kms_key_rds_arn]
  }
}

resource "aws_iam_role_policy" "worker" {
  name   = "worker"
  role   = aws_iam_role.service["worker"].id
  policy = data.aws_iam_policy_document.worker.json
}

# --- Forum -----------------------------------------------------------------

data "aws_iam_policy_document" "forum" {
  statement {
    sid       = "Attachments"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject"]
    resources = ["${var.bucket_forum_arn}/*"]
  }

  statement {
    sid       = "ListAttachments"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.bucket_forum_arn]
  }

  statement {
    sid       = "ReadOwnSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.secret_forum_api_arn]
  }

  statement {
    sid       = "Decrypt"
    effect    = "Allow"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [var.kms_key_s3_arn]
  }

  # The database secrets are encrypted with the RDS key, not the S3 key, so a
  # grant on the S3 key alone does not let this role read them: Secrets Manager
  # decrypts with the key the secret was written under. Without this statement
  # every GetSecretValue in modules/database/secrets.tf fails at start-up.
  statement {
    sid       = "DecryptDatabaseSecret"
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [var.kms_key_rds_arn]
  }
}

resource "aws_iam_role_policy" "forum" {
  name   = "forum"
  role   = aws_iam_role.service["forum"].id
  policy = data.aws_iam_policy_document.forum.json
}
