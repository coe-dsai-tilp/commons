variable "name" {
  type = string
}

variable "s3_vpc_endpoint_id" {
  description = "Gateway endpoint id. The bucket policies refuse object access from anywhere else."
  type        = string
}

variable "uploads_expiry_days" {
  description = "Days before an uploaded ZIP is deleted. Matches the 30-day retention on the upload table."
  type        = number
  default     = 30
}

variable "abort_incomplete_multipart_days" {
  description = "Days before an unfinished multipart upload is aborted and its parts deleted."
  type        = number
  default     = 7
}

variable "archive_transition_days" {
  description = "Days before archived audit and edge logs move to Glacier Instant Retrieval."
  type        = number
  default     = 90
}

variable "archive_expiry_days" {
  description = "Days before an audit archive expires. Seven years, a placeholder until legal says otherwise."
  type        = number
  default     = 2555
}

variable "archive_audit_prefix" {
  description = "Prefix inside the archive bucket that holds audit archives. The seven-year expiry rule is filtered to it, so it cannot reach the database dumps in the same bucket."
  type        = string
  default     = "audit/"
}

variable "db_backup_prefix" {
  description = "Prefix inside the archive bucket that holds the PostgreSQL dumps. modules/backup writes here and the worker's IAM grant is scoped to it, so the three cannot drift."
  type        = string
  default     = "db-backups"
}

variable "backup_deep_archive_min_days" {
  description = "How long a replaced six-monthly copy is kept. Deep Archive bills a 180-day minimum storage duration, so a shorter noncurrent rule would pay for storage it had already deleted."
  type        = number
  default     = 180
}

variable "logpush_role_arns" {
  description = "IAM role ARNs that Cloudflare Logpush assumes to write edge logs. Create the role in Cloudflare's Logpush setup for this bucket and paste its ARN here. Empty means the Logpush bucket accepts no writes: nothing is configured until the role exists."
  type        = list(string)
  default     = []
}

variable "tags" {
  type = map(string)
}
