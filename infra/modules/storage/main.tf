# Six buckets, none of them public:
#
#   uploads      course ZIPs in flight, multipart, deleted after 30 days
#   content      the revision files: gated objects and the public prefix
#   forum        the forum's attachments
#   archive      audit archives
#   access-logs  S3 server access logs, written by the S3 service itself
#   logpush      Cloudflare edge logs, written by Cloudflare's Logpush service
#
# No object URL reaches a client. The content bucket's public prefix is public
# in the sense that the edge serves it to anyone; the bucket itself stays
# private and is read only through the VPC endpoint.
#
# The last two are separate buckets on purpose, and both are SSE-S3 rather than
# SSE-KMS:
#
#   access-logs  AWS documents that the destination bucket for S3 server access
#                logs must default to SSE-S3. With SSE-KMS, delivery can fail
#                or arrive encrypted with a key the service cannot use. That is
#                finding X14 in archive/docs/infra-audit-log.md; option 1.
#   logpush      Cloudflare writes from its own network with a role we give it,
#                not through our VPC endpoint and not with our KMS key. That is
#                finding X3; option 1.
#
# The four KMS buckets keep the customer-managed key, which is what lets access
# be revoked at the key level (decision D11).

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id

  # Customer-managed key, object access only through the VPC endpoint.
  buckets = {
    uploads = "${var.name}-uploads-${local.account_id}"
    content = "${var.name}-content-${local.account_id}"
    forum   = "${var.name}-forum-${local.account_id}"
    archive = "${var.name}-archive-${local.account_id}"
  }

  # S3-managed encryption, written by an AWS or Cloudflare service from outside
  # the VPC. No customer-managed key: neither service can use one here.
  log_buckets = {
    access_logs = "${var.name}-access-logs-${local.account_id}"
    logpush     = "${var.name}-logpush-${local.account_id}"
  }

  all_buckets = merge(local.buckets, local.log_buckets)

  # Buckets whose object operations are refused unless the request arrives
  # through the S3 gateway endpoint. The Logpush bucket is not one of them: its
  # writer is on Cloudflare's network by definition.
  endpoint_only = merge(local.buckets, { access_logs = local.log_buckets.access_logs })
}

# --- Key -------------------------------------------------------------------

data "aws_iam_policy_document" "s3_key" {
  statement {
    sid    = "AccountRoot"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${local.account_id}:root"]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }

  # The log-delivery statement that used to sit here is gone: S3 server access
  # logs now go to the SSE-S3 access-logs bucket, so the key no longer encrypts
  # anything the logging service writes (X14, option 1).
}

resource "aws_kms_key" "s3" {
  description             = "${var.name} S3 objects"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.s3_key.json

  tags = var.tags
}

resource "aws_kms_alias" "s3" {
  name          = "alias/${var.name}-s3"
  target_key_id = aws_kms_key.s3.key_id
}

# --- Buckets ---------------------------------------------------------------

resource "aws_s3_bucket" "uploads" {
  bucket = local.buckets.uploads
  tags   = merge(var.tags, { Purpose = "course-uploads" })
}

resource "aws_s3_bucket" "content" {
  bucket = local.buckets.content
  tags   = merge(var.tags, { Purpose = "revision-content" })
}

resource "aws_s3_bucket" "forum" {
  bucket = local.buckets.forum
  tags   = merge(var.tags, { Purpose = "forum-attachments" })
}

resource "aws_s3_bucket" "archive" {
  bucket = local.buckets.archive
  tags   = merge(var.tags, { Purpose = "audit-archive" })
}

resource "aws_s3_bucket" "access_logs" {
  bucket = local.log_buckets.access_logs
  tags   = merge(var.tags, { Purpose = "s3-access-logs" })
}

resource "aws_s3_bucket" "logpush" {
  bucket = local.log_buckets.logpush
  tags   = merge(var.tags, { Purpose = "edge-logs-logpush" })
}

resource "aws_s3_bucket_ownership_controls" "all" {
  for_each = local.all_buckets

  bucket = each.value

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "all" {
  for_each = local.all_buckets

  bucket = each.value

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "all" {
  for_each = local.all_buckets

  bucket = each.value

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "all" {
  for_each = local.buckets

  bucket = each.value

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3.arn
    }
    bucket_key_enabled = true
  }
}

# SSE-S3 for the two log buckets. The S3 access log destination requires it;
# Logpush has no way to use a customer-managed key in this account.
resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  for_each = local.log_buckets

  bucket = each.value

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# --- Lifecycle -------------------------------------------------------------

# The review found that nothing aborted incomplete multipart uploads, so parts
# billed forever. This is the rule that stops it, on every bucket, not only the
# one that receives uploads.
resource "aws_s3_bucket_lifecycle_configuration" "uploads" {
  bucket = aws_s3_bucket.uploads.id

  rule {
    id     = "abort-incomplete-multipart"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = var.abort_incomplete_multipart_days
    }
  }

  rule {
    id     = "expire-uploads"
    status = "Enabled"

    filter {}

    expiration {
      days = var.uploads_expiry_days
    }

    noncurrent_version_expiration {
      noncurrent_days = 7
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "content" {
  bucket = aws_s3_bucket.content.id

  rule {
    id     = "abort-incomplete-multipart"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = var.abort_incomplete_multipart_days
    }
  }

  # Objects are immutable by path (the key carries rev_no), so an old version
  # is only ever the result of a bad write. Keep it a month, then drop it.
  rule {
    id     = "expire-noncurrent"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "forum" {
  bucket = aws_s3_bucket.forum.id

  rule {
    id     = "abort-incomplete-multipart"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = var.abort_incomplete_multipart_days
    }
  }

  rule {
    id     = "expire-noncurrent"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

# The archive bucket holds two kinds of object with two different lifetimes,
# so it carries three rules with disjoint prefixes instead of one rule for
# everything. The rule that stood here was unfiltered and expired every object
# at 2555 days, which would have deleted the six-monthly dumps D10a asks to keep
# beyond the yearly tiers.
#
#   <archive_audit_prefix>   audit archives: seven years, Glacier IR at 90 days
#   <db_backup_prefix>/rotating/     the four rotating dump tiers, pruned by the
#                            dump script, so no expiry here
#   <db_backup_prefix>/six-monthly/  the Deep Archive copies, never expired
#
# Anything written outside those prefixes now gets no lifecycle at all. That is
# deliberate: an unfiltered rule cannot exclude a prefix, and a rule that
# silently deletes data nobody classified is worse than no rule.
resource "aws_s3_bucket_lifecycle_configuration" "archive" {
  bucket = aws_s3_bucket.archive.id

  rule {
    id     = "audit-archive-and-expire"
    status = "Enabled"

    filter {
      prefix = var.archive_audit_prefix
    }

    transition {
      days          = var.archive_transition_days
      storage_class = "GLACIER_IR"
    }

    expiration {
      days = var.archive_expiry_days
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  # The rotating tiers are pruned by count in the dump script (48 half-hourly,
  # 49 three-hourly, 31 daily, 52 weekly), so S3 must not expire them as well:
  # an age rule and a count rule together delete copies the rotation still
  # wants. Tiering is immediate because a dump is read back only by a restore,
  # and Glacier Instant Retrieval returns in milliseconds.
  rule {
    id     = "db-backups-rotating"
    status = "Enabled"

    filter {
      prefix = "${var.db_backup_prefix}/rotating/"
    }

    transition {
      days          = 0
      storage_class = "GLACIER_IR"
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  # One copy every six months, kept beyond the yearly tiers. Deep Archive, no
  # expiry. The noncurrent version is kept 180 days rather than 30 because Deep
  # Archive bills a 180-day minimum storage duration: expiring an overwritten
  # copy sooner would charge for the days it did not exist.
  rule {
    id     = "db-backups-six-monthly"
    status = "Enabled"

    filter {
      prefix = "${var.db_backup_prefix}/six-monthly/"
    }

    transition {
      days          = 0
      storage_class = "DEEP_ARCHIVE"
    }

    noncurrent_version_expiration {
      noncurrent_days = var.backup_deep_archive_min_days
    }
  }

  rule {
    id     = "abort-incomplete-multipart"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = var.abort_incomplete_multipart_days
    }
  }
}

# The two log buckets carry the archive's lifecycle, so edge and access logs are
# kept in India for the same period as the audit archive (X3 and X14).
resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  for_each = local.log_buckets

  bucket = each.value

  rule {
    id     = "archive-and-expire"
    status = "Enabled"

    filter {}

    transition {
      days          = var.archive_transition_days
      storage_class = "GLACIER_IR"
    }

    expiration {
      days = var.archive_expiry_days
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  rule {
    id     = "abort-incomplete-multipart"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = var.abort_incomplete_multipart_days
    }
  }
}

# --- Access logging --------------------------------------------------------

# Server access logs go to their own SSE-S3 bucket. They used to go to the
# archive bucket, which is SSE-KMS, and AWS documents that the destination of
# server access logs must default to SSE-S3 (X14).
resource "aws_s3_bucket_logging" "uploads" {
  bucket        = aws_s3_bucket.uploads.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "s3-access/uploads/"
}

resource "aws_s3_bucket_logging" "content" {
  bucket        = aws_s3_bucket.content.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "s3-access/content/"
}

resource "aws_s3_bucket_logging" "forum" {
  bucket        = aws_s3_bucket.forum.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "s3-access/forum/"
}

# --- Bucket policies -------------------------------------------------------

# Every bucket except the Logpush one: TLS only, and object access only from
# inside the VPC through the S3 gateway endpoint. The log delivery service is
# the one exception.
data "aws_iam_policy_document" "restricted" {
  for_each = local.endpoint_only

  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    resources = [
      "arn:aws:s3:::${each.value}",
      "arn:aws:s3:::${each.value}/*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  # Object operations only. Bucket configuration stays with IAM, because
  # Terraform applies it from outside the VPC.
  statement {
    sid    = "DenyOutsideVpcEndpoint"
    effect = "Deny"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:DeleteObjectVersion",
      "s3:AbortMultipartUpload",
      "s3:ListMultipartUploadParts",
      "s3:ListBucket",
      "s3:ListBucketMultipartUploads",
      "s3:PutObjectTagging",
      "s3:GetObjectTagging",
    ]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    resources = [
      "arn:aws:s3:::${each.value}",
      "arn:aws:s3:::${each.value}/*",
    ]

    condition {
      test     = "StringNotEquals"
      variable = "aws:sourceVpce"
      values   = [var.s3_vpc_endpoint_id]
    }

    condition {
      test     = "StringNotEquals"
      variable = "aws:PrincipalServiceName"
      values   = ["logging.s3.amazonaws.com"]
    }
  }
}

resource "aws_s3_bucket_policy" "uploads" {
  bucket = aws_s3_bucket.uploads.id
  policy = data.aws_iam_policy_document.restricted["uploads"].json
}

resource "aws_s3_bucket_policy" "content" {
  bucket = aws_s3_bucket.content.id
  policy = data.aws_iam_policy_document.restricted["content"].json
}

resource "aws_s3_bucket_policy" "forum" {
  bucket = aws_s3_bucket.forum.id
  policy = data.aws_iam_policy_document.restricted["forum"].json
}

resource "aws_s3_bucket_policy" "archive" {
  bucket = aws_s3_bucket.archive.id
  policy = data.aws_iam_policy_document.restricted["archive"].json
}

# The access log bucket is endpoint-only like the rest, plus the one principal
# that has to write to it from outside: the S3 log delivery service.
data "aws_iam_policy_document" "access_logs" {
  source_policy_documents = [data.aws_iam_policy_document.restricted["access_logs"].json]

  statement {
    sid     = "AllowS3LogDelivery"
    effect  = "Allow"
    actions = ["s3:PutObject"]

    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    resources = ["arn:aws:s3:::${local.log_buckets.access_logs}/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  policy = data.aws_iam_policy_document.access_logs.json
}

# The Logpush bucket cannot be endpoint-only: Cloudflare writes from its own
# network. So it is TLS-only, and the only principal allowed to write is the
# role Cloudflare assumes, which is supplied as a variable. With no role
# supplied the bucket exists, is empty, and accepts nothing: Logpush is not
# configured until someone creates the role in Cloudflare's dashboard and puts
# its ARN in logpush_role_arns.
data "aws_iam_policy_document" "logpush" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    resources = [
      "arn:aws:s3:::${local.log_buckets.logpush}",
      "arn:aws:s3:::${local.log_buckets.logpush}/*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  dynamic "statement" {
    for_each = length(var.logpush_role_arns) > 0 ? [1] : []

    content {
      sid     = "AllowLogpushRole"
      effect  = "Allow"
      actions = ["s3:PutObject", "s3:AbortMultipartUpload"]

      principals {
        type        = "AWS"
        identifiers = var.logpush_role_arns
      }

      resources = ["arn:aws:s3:::${local.log_buckets.logpush}/*"]
    }
  }
}

resource "aws_s3_bucket_policy" "logpush" {
  bucket = aws_s3_bucket.logpush.id
  policy = data.aws_iam_policy_document.logpush.json
}
