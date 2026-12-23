# Every environment-specific value is a variable here. Defaults are the pilot
# values chosen in docs/decisions.md, not universal truths.

variable "aws_region" {
  description = "AWS region. ap-south-1 (Mumbai) is a frozen design decision: PostgreSQL and S3 stay in India."
  type        = string
  default     = "ap-south-1"
}

variable "project" {
  description = "Short project name, used as the first half of every resource name."
  type        = string
  default     = "commons"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,15}$", var.project))
    error_message = "project must be 2-16 characters of lowercase letters, digits and hyphens."
  }
}

variable "environment" {
  description = "Environment name: pilot, staging, production."
  type        = string
  default     = "pilot"

  validation {
    condition     = contains(["pilot", "staging", "production"], var.environment)
    error_message = "environment must be one of: pilot, staging, production."
  }
}

variable "cost_centre" {
  description = "Tag value for cost allocation reports. Set to whatever the institution uses."
  type        = string
  default     = "tilp"
}

variable "extra_tags" {
  description = "Additional tags merged into every resource."
  type        = map(string)
  default     = {}
}

# No default on purpose. The tree shipped with an empty default, which meant
# every alarm in it published to a topic with no subscriber: silent, and green
# in the console. A plan now stops until someone names the address that should
# receive them.
variable "alert_email" {
  description = "Address subscribed to the alarm topic. Required: with no subscriber every alarm in this tree is silent. Confirm the subscription from the email SNS sends after the first apply, or the alarms still notify nobody."
  type        = string

  validation {
    condition     = can(regex("^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$", var.alert_email))
    error_message = "alert_email must be one email address, for example ops@example.org. With no subscriber the alarm topic notifies nobody."
  }
}

# --- Network ---------------------------------------------------------------

variable "vpc_cidr" {
  description = "VPC CIDR. /16 gives room for the /24 public, private and database subnets this layout makes."
  type        = string
  default     = "10.20.0.0/16"
}

variable "availability_zone_count" {
  description = "Number of AZs. Two is the minimum for an RDS subnet group and for surviving one AZ."
  type        = number
  default     = 2

  validation {
    condition     = var.availability_zone_count >= 2 && var.availability_zone_count <= 3
    error_message = "availability_zone_count must be 2 or 3."
  }
}

variable "single_nat_gateway" {
  description = "One NAT gateway instead of one per AZ. Cheaper, but an AZ failure takes outbound traffic with it."
  type        = bool
  default     = true
}

variable "enable_interface_endpoints" {
  description = "Add VPC interface endpoints for SSM, Secrets Manager and CloudWatch Logs. Costs about $7 per endpoint per AZ; with NAT in place it is optional."
  type        = bool
  default     = false
}

variable "flow_log_retention_days" {
  description = "Retention for VPC flow logs in CloudWatch. CERT-In directions point at 180 days; one year keeps a margin."
  type        = number
  default     = 365
}

variable "edge_allow_cidrs" {
  description = "CIDRs allowed to reach the origin on 443. Default is Cloudflare's published IPv4 ranges: the origin is meant to be reachable only through the edge. Refresh from https://www.cloudflare.com/ips-v4 before a production apply."
  type        = list(string)
  default = [
    "173.245.48.0/20",
    "103.21.244.0/22",
    "103.22.200.0/22",
    "103.31.4.0/22",
    "141.101.64.0/18",
    "108.162.192.0/18",
    "190.93.240.0/20",
    "188.114.96.0/20",
    "197.234.240.0/22",
    "198.41.128.0/17",
    "162.158.0.0/15",
    "104.16.0.0/13",
    "104.24.0.0/14",
    "172.64.0.0/13",
    "131.0.72.0/22",
  ]
}

variable "edge_allow_http" {
  description = "Allow port 80 to the origin. Off by default: the certificate is issued by DNS-01 and Cloudflare does the HTTP to HTTPS redirect, so the origin needs no port 80 at all. See decision D16 and finding X4. Turning this on opens 80 to the whole internet for ACME http-01."
  type        = bool
  default     = false
}

variable "admin_allow_cidrs" {
  description = "CIDRs allowed to reach the edge over SSH. Empty means no SSH at all, which is the design: administration goes through SSM."
  type        = list(string)
  default     = []
}

# --- Storage ---------------------------------------------------------------

variable "logpush_role_arns" {
  description = "IAM role ARNs that Cloudflare Logpush assumes to write edge logs into the logpush bucket. Empty means no Logpush job is wired: the bucket takes no writes. See decision D17."
  type        = list(string)
  default     = []
}

# --- Compute ---------------------------------------------------------------

variable "instance_type_edge" {
  description = "Instance type for the reverse proxy. It terminates TLS and streams files; it holds no state."
  type        = string
  default     = "t4g.small"
}

variable "instance_type_api" {
  description = "Instance type for the Core API."
  type        = string
  default     = "t4g.small"
}

variable "instance_type_worker" {
  description = "Instance type for the workers. Revision builds unzip and hash bundles, so it is the largest."
  type        = string
  default     = "t4g.medium"
}

variable "instance_type_forum" {
  description = "Instance type for the forum service."
  type        = string
  default     = "t4g.small"
}

variable "enable_forum" {
  description = "Provision the forum host. The forum is a separate service with its own database and deployment; set false for a Core-only bring-up."
  type        = bool
  default     = true
}

variable "root_volume_size_gb" {
  description = "Root volume size per instance, gp3 and encrypted."
  type        = number
  default     = 30
}

# --- Database --------------------------------------------------------------

variable "db_engine_version" {
  description = "PostgreSQL major version. The design requires 16 or later."
  type        = string
  default     = "16"
}

variable "db_instance_class" {
  description = "RDS instance class. db.t4g.medium is the pilot default; db.t4g.small is enough to smoke-test."
  type        = string
  default     = "db.t4g.medium"
}

variable "db_allocated_storage" {
  description = "Initial storage in GB."
  type        = number
  default     = 100
}

variable "db_max_allocated_storage" {
  description = "Storage autoscaling ceiling in GB. 0 disables autoscaling."
  type        = number
  default     = 500
}

variable "db_multi_az" {
  description = "Multi-AZ standby. Off for the pilot to keep the bill down; on for anything that must survive an AZ failure."
  type        = bool
  default     = false
}

variable "db_backup_retention_days" {
  description = "Automated backup retention. This is also the point-in-time recovery window."
  type        = number
  default     = 7

  validation {
    condition     = var.db_backup_retention_days >= 1 && var.db_backup_retention_days <= 35
    error_message = "db_backup_retention_days must be between 1 and 35."
  }
}

variable "db_backup_window" {
  description = "Daily backup window in UTC. 18:30-19:00 UTC is 00:00-00:30 IST."
  type        = string
  default     = "18:30-19:00"
}

variable "db_maintenance_window" {
  description = "Weekly maintenance window in UTC. Sunday 19:30-20:30 UTC is Monday 01:00-02:00 IST."
  type        = string
  default     = "sun:19:30-sun:20:30"
}

variable "db_deletion_protection" {
  description = "Refuse to delete the database. Turn off deliberately, never by accident."
  type        = bool
  default     = true
}

variable "db_performance_insights" {
  description = "Performance Insights on the database."
  type        = bool
  default     = true
}

variable "db_log_min_duration_ms" {
  description = "Log statements slower than this, in ms. 0 logs every statement, which is too much for production."
  type        = number
  default     = 500
}

# --- Queue -----------------------------------------------------------------

variable "queue_visibility_timeout" {
  description = "Seconds a received message stays invisible. Must exceed the longest job, because revision builds are slow."
  type        = number
  default     = 900
}

variable "queue_max_receive_count" {
  description = "Deliveries before a message moves to the dead-letter queue."
  type        = number
  default     = 5
}

variable "queue_message_retention_seconds" {
  description = "How long an unconsumed message stays on the queue. Four days is the SQS maximum."
  type        = number
  default     = 345600
}

# --- Scheduled jobs --------------------------------------------------------

variable "enable_schedules" {
  description = "Create the EventBridge schedules that run maintenance and the audit partition check."
  type        = bool
  default     = true
}

variable "maintenance_schedule_expression" {
  description = "How often the hourly maintenance job runs. rate(1 hour) matches the design."
  type        = string
  default     = "rate(1 hour)"
}

variable "maintenance_schedule_timezone" {
  description = "Timezone for the schedule. The platform time zone is IST everywhere."
  type        = string
  default     = "Asia/Kolkata"
}

# --- Bootstrap -------------------------------------------------------------

variable "platform_admin_oidc_subject" {
  description = "OIDC subject of the first platform admin, used once by src/bootstrap/platform_admin.sql. Empty skips it: no admin is created and the bootstrap is run by hand later."
  type        = string
  default     = ""
}

variable "platform_admin_email" {
  description = "Email of the first platform admin. Only used when platform_admin_oidc_subject is set."
  type        = string
  default     = ""
}

variable "app_log_retention_days" {
  description = "Retention for the application, proxy and cloud-init log groups, per stream. One year matches the flow logs and the SSM session transcripts."
  type        = number
  default     = 365
}

variable "disk_used_percent_threshold" {
  description = "Root volume usage that raises the per-instance disk alarm. A full volume stops PostgreSQL and the containers."
  type        = number
  default     = 85
}

variable "enable_log_delivery_alarms" {
  description = "Alarm when a log group receives nothing for log_delivery_alarm_hours. On by default: a stopped CloudWatch agent used to be invisible. Turn it off before there is traffic if an idle platform's daily alarm is worse than the signal."
  type        = bool
  default     = true
}

variable "log_delivery_alarm_hours" {
  description = "Hours of silence in a log group before the delivery alarm fires. 24 is a daily nudge rather than a page."
  type        = number
  default     = 24
}

variable "enable_cloudwatch_agent" {
  description = "Install and start the CloudWatch agent on every host at first boot, shipping nginx, application and cloud-init logs to their log groups. See Q5."
  type        = bool
  default     = true
}

variable "container_image" {
  description = "The application image (API, workers and migrations in one image, per conduct-migrations.md), as <registry>/<repository>:<tag>. The registry is the ECR repository this tree creates; the tag is immutable, so a deployed tag cannot change meaning. Empty means the migration gate must be given an image tag when it is run."
  type        = string
  default     = ""
}
