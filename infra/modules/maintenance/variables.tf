variable "name" { type = string }
variable "region" { type = string }
variable "worker_instance_id" { type = string }
variable "migrator_secret_arn" { type = string }
variable "master_secret_arn" { type = string }
variable "api_secret_arn" { type = string }
variable "worker_secret_arn" { type = string }
variable "forum_api_secret_arn" { type = string }
variable "forum_worker_secret_arn" { type = string }
variable "core_database" { type = string }
variable "forum_database" { type = string }
variable "enable_forum" { type = bool }
variable "container_image" { type = string }
variable "admin_oidc_subject" { type = string }
variable "admin_email" { type = string }
variable "enable_schedules" { type = bool }
variable "schedule_expression" { type = string }
variable "schedule_timezone" { type = string }
variable "tags" { type = map(string) }

variable "image_workdir" {
  description = "Where the image keeps the repository. dbmate and src/ are read from here."
  type        = string
  default     = "/app"
}

variable "core_migrations_dir" {
  description = "Migrations directory inside the image for the core database."
  type        = string
  default     = "/app/src/migrations"
}

variable "forum_migrations_dir" {
  description = "Migrations directory inside the image for the forum database. This is pgdb's src/forum/migrations, not the copy in this repository: that copy stops at 2026-12-16, and the real migrations start again at 20261227 with a different baseline, so applying the stale one creates a schema the forum service does not match. The image has to carry pgdb's copy; the gate applies it with dbmate and records versions in the forum database's own schema_migrations."
  type        = string
  default     = "/app/pgdb/src/forum/migrations"
}
