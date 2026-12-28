variable "name" { type = string }
variable "db_subnet_group_name" { type = string }
variable "security_group_id" { type = string }
variable "engine_version" { type = string }
variable "instance_class" { type = string }
variable "allocated_storage" { type = number }
variable "max_allocated_storage" { type = number }
variable "multi_az" { type = bool }
variable "backup_retention_days" { type = number }
variable "backup_window" { type = string }
variable "maintenance_window" { type = string }
variable "deletion_protection" { type = bool }
variable "performance_insights" { type = bool }
variable "log_min_duration_ms" { type = number }
variable "tags" { type = map(string) }

variable "core_database_name" {
  description = "Core database name."
  type        = string
  default     = "commons"
}

variable "forum_database_name" {
  description = "Forum database name. A separate database, not a separate schema: the forum owns its own data."
  type        = string
  default     = "forum"
}

variable "master_username" {
  description = "RDS master user. It is not a person's login and no service uses it; it exists to create roles once."
  type        = string
  default     = "commons_master"
}

variable "log_retention_days" {
  description = "Retention for the PostgreSQL and upgrade log groups RDS exports. Without a group created here, RDS creates its own and the logs are kept forever."
  type        = number
  default     = 365
}

variable "alarm_actions" {
  description = "SNS topic ARNs for the database alarms."
  type        = list(string)
  default     = []
}
