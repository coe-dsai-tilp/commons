variable "name" { type = string }
variable "region" { type = string }
variable "public_subnet_id" { type = string }
variable "private_subnet_ids" { type = list(string) }

variable "edge_security_group_id" { type = string }
variable "api_security_group_id" { type = string }
variable "worker_security_group_id" { type = string }
variable "forum_security_group_id" { type = string }

variable "instance_type_edge" { type = string }
variable "instance_type_api" { type = string }
variable "instance_type_worker" { type = string }
variable "instance_type_forum" { type = string }
variable "root_volume_size_gb" { type = number }
variable "enable_forum" { type = bool }

variable "bucket_uploads_arn" { type = string }
variable "bucket_uploads_id" { type = string }
variable "bucket_content_arn" { type = string }
variable "bucket_content_id" { type = string }
variable "bucket_forum_arn" { type = string }
variable "bucket_forum_id" { type = string }
variable "bucket_archive_arn" { type = string }
variable "kms_key_s3_arn" { type = string }

variable "queue_arn" { type = string }
variable "queue_url" { type = string }

variable "secret_api_arn" { type = string }
variable "secret_worker_arn" { type = string }
variable "secret_migrator_arn" { type = string }
variable "secret_forum_api_arn" { type = string }

variable "ssm_session_log_retention_days" {
  description = "Retention for the CloudWatch log group that holds SSM session transcripts. One year matches the flow logs and the CERT-In direction."
  type        = number
  default     = 365
}

variable "alarm_actions" {
  type    = list(string)
  default = []
}
variable "tags" { type = map(string) }
