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

variable "kms_key_rds_arn" {
  description = "The key that encrypts the database secrets. Every role that reads one of those secrets needs kms:Decrypt on it, separately from the S3 key: Secrets Manager decrypts with the key the secret was written under, and a secret written under the RDS key cannot be read with a grant on the S3 key."
  type        = string
}

variable "ecr_repository_arn" {
  description = "The image repository. Each host pulls from it with its instance role; Q7 in the audit log is the question this answers, and the repository itself is in modules/registry."
  type        = string
}

variable "ecr_repository_url" {
  description = "The repository URL, <account>.dkr.ecr.<region>.amazonaws.com/<name>. The first-boot script takes the registry host from it for the docker login; the pull permission itself comes from ecr_repository_arn."
  type        = string
}

variable "app_log_retention_days" {
  description = "Retention for the application, proxy and cloud-init log groups. One year matches the flow logs, the SSM session transcripts and the CERT-In direction."
  type        = number
  default     = 365
}

variable "enable_cloudwatch_agent" {
  description = "Install and start the CloudWatch agent in the first-boot script, shipping nginx, application and cloud-init logs to the log groups this module creates. Off leaves the groups empty and the logs on the instance."
  type        = bool
  default     = true
}

variable "queue_arn" { type = string }
variable "queue_url" { type = string }

variable "secret_api_arn" { type = string }
variable "secret_worker_arn" { type = string }
variable "secret_migrator_arn" { type = string }
variable "secret_forum_api_arn" { type = string }
variable "secret_forum_worker_arn" { type = string }

variable "secret_master_arn" {
  description = "The RDS managed master secret. Only the migration gate reads it, for the bootstrap, which runs as the master user; the worker role carries the grant because the gate runs there."
  type        = string
}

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

variable "disk_used_percent_threshold" {
  description = "Root volume usage that raises the disk alarm. A full volume stops PostgreSQL and the containers, so this is the one capacity alarm worth having before there are dashboards."
  type        = number
  default     = 85
}

variable "enable_log_delivery_alarms" {
  description = "Alarm when a log group receives nothing for log_delivery_alarm_hours. On by default because silence is the failure this covers; turn it off before there is traffic if an idle platform's daily alarm is worse than the signal."
  type        = bool
  default     = true
}

variable "log_delivery_alarm_hours" {
  description = "Hours of silence in a log group before the delivery alarm fires. 24 is a daily nudge rather than a page, because an idle pilot is legitimately silent."
  type        = number
  default     = 24
}
