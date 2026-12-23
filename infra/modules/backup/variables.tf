variable "name" { type = string }

variable "region" {
  description = "Region for the SSM document's aws calls. The bucket and the secret are in this region too."
  type        = string
}

variable "bucket_archive_id" {
  description = "The archive bucket the dumps are written to. The worker already holds a write grant on it; the list and delete grants that pruning needs are in modules/compute/iam.tf, scoped to db_backup_prefix."
  type        = string
}

variable "kms_key_s3_arn" {
  description = "The key that encrypts the archive bucket and the secrets written for it. The passphrase secret uses it, and the worker role already holds kms:Decrypt on it."
  type        = string
}

variable "db_backup_prefix" {
  description = "Prefix inside the archive bucket. modules/storage uses the same value for the lifecycle rules, so the dumps and their rules cannot drift apart."
  type        = string
  default     = "db-backups"
}

variable "database_url_secret_arn" {
  description = "Secret holding the login the dump connects with. Default wiring is the migrator: it is the owner, so the dump carries every table, and the worker already reads that secret. The secret must carry either a Postgres connection string in the field named by database_url_secret_field, or username, password, host, port and dbname. Either shape works, so this module does not care whether the database is RDS or a server someone runs."
  type        = string
}

variable "database_url_secret_field" {
  description = "Field of the secret that holds the connection string. Every secret this tree writes has one, in `url`; a secret that has no such field falls back to building the connection string from the login fields."
  type        = string
  default     = "url"
}

variable "metric_namespace" {
  description = "CloudWatch namespace for the backup-age metric the dump script publishes. The alarm below reads the same namespace."
  type        = string
  default     = "Commons/Backup"
}

variable "max_backup_age_minutes" {
  description = "Age at which the newest dump counts as too old. Ninety minutes is three missed half-hourly runs: a single failed dump is a warning in the journal, three in a row is a page."
  type        = number
  default     = 90
}

variable "keep_half_hourly" {
  description = "Half-hourly copies kept: one day. Decision D10a."
  type        = number
  default     = 48
}

variable "keep_three_hourly" {
  description = "Three-hourly copies kept: one week. Decision D10a."
  type        = number
  default     = 49
}

variable "keep_daily" {
  description = "Daily copies kept: a month. Decision D10a."
  type        = number
  default     = 31
}

variable "keep_weekly" {
  description = "Weekly copies kept: a year. Decision D10a."
  type        = number
  default     = 52
}

variable "keep_six_monthly" {
  description = "Six-monthly copies kept. 0 keeps all of them: two a year in Deep Archive is small, and D10a asks for one every six months beyond the yearly tiers rather than a bounded count."
  type        = number
  default     = 0
}

variable "alarm_actions" {
  description = "SNS topic ARNs for the backup-age alarm."
  type        = list(string)
  default     = []
}

variable "tags" { type = map(string) }
