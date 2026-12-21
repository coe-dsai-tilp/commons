# Four buckets, all private:
#
#   uploads  course ZIPs in flight, multipart, deleted after 30 days
#   content  the revision files: gated objects and the public prefix
#   forum    the forum's attachments
#   archive  audit archives, edge logs, S3 access logs
#
# No bucket is public and no object URL reaches a client. The content bucket's
# public prefix is public in the sense that the edge serves it to anyone; the
# bucket itself stays private and is read only through the VPC endpoint.

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id

  buckets = {
    uploads = "${var.name}-uploads-${local.account_id}"
    content = "${var.name}-content-${local.account_id}"
    forum   = "${var.name}-forum-${local.account_id}"
    archive = "${var.name}-archive-${local.account_id}"
  }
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

  # S3 server access logging writes into the archive bucket with its own
  # service principal, so the key has to let it encrypt.
  statement {
    sid    = "S3LogDelivery"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    actions   = ["kms:GenerateDataKey*", "kms:Decrypt"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }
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
  tags   = merge(var.tags, { Purpose = "audit-and-logs" })
}

resource "aws_s3_bucket_ownership_controls" "all" {
  for_each = local.buckets

  bucket = each.value

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "all" {
  for_each = local.buckets

  bucket = each.value

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "all" {
  for_each = local.buckets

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

resource "aws_s3_bucket_lifecycle_configuration" "archive" {
  bucket = aws_s3_bucket.archive.id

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

resource "aws_s3_bucket_logging" "uploads" {
  bucket        = aws_s3_bucket.uploads.id
  target_bucket = aws_s3_bucket.archive.id
  target_prefix = "s3-access/uploads/"
}

resource "aws_s3_bucket_logging" "content" {
  bucket        = aws_s3_bucket.content.id
  target_bucket = aws_s3_bucket.archive.id
  target_prefix = "s3-access/content/"
}

resource "aws_s3_bucket_logging" "forum" {
  bucket        = aws_s3_bucket.forum.id
  target_bucket = aws_s3_bucket.archive.id
  target_prefix = "s3-access/forum/"
}

# --- Bucket policies -------------------------------------------------------

# Every bucket: TLS only, and object access only from inside the VPC through
# the S3 gateway endpoint. The log delivery service is the one exception.
data "aws_iam_policy_document" "restricted" {
  for_each = local.buckets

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

data "aws_iam_policy_document" "archive" {
  source_policy_documents = [data.aws_iam_policy_document.restricted["archive"].json]

  statement {
    sid     = "AllowS3LogDelivery"
    effect  = "Allow"
    actions = ["s3:PutObject"]

    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    resources = ["arn:aws:s3:::${local.buckets.archive}/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "archive" {
  bucket = aws_s3_bucket.archive.id
  policy = data.aws_iam_policy_document.archive.json
}
