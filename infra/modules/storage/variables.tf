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
  description = "Days before archived logs expire. Seven years, a placeholder until legal says otherwise."
  type        = number
  default     = 2555
}

variable "logpush_role_arns" {
  description = "IAM role ARNs that Cloudflare Logpush assumes to write edge logs. Create the role in Cloudflare's Logpush setup for this bucket and paste its ARN here. Empty means the Logpush bucket accepts no writes: nothing is configured until the role exists."
  type        = list(string)
  default     = []
}

variable "tags" {
  type = map(string)
}
