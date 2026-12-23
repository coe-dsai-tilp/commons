# The platform from docs/architecture.md and docs/services-split.md, as code.
# Read docs/decisions.md before the first apply: every default that the design
# left open is listed there with the reason.

module "alerts" {
  source = "./modules/alerts"

  name  = local.name
  email = var.alert_email
  tags  = local.tags
}

module "network" {
  source = "./modules/network"

  name                       = local.name
  vpc_cidr                   = var.vpc_cidr
  availability_zone_count    = var.availability_zone_count
  single_nat_gateway         = var.single_nat_gateway
  enable_interface_endpoints = var.enable_interface_endpoints
  flow_log_retention_days    = var.flow_log_retention_days
  edge_allow_cidrs           = var.edge_allow_cidrs
  edge_allow_http            = var.edge_allow_http
  admin_allow_cidrs          = var.admin_allow_cidrs
  tags                       = local.tags
}

module "storage" {
  source = "./modules/storage"

  name               = local.name
  s3_vpc_endpoint_id = module.network.s3_vpc_endpoint_id
  logpush_role_arns  = var.logpush_role_arns

  # One prefix, three consumers: the lifecycle rules here, the dump script in
  # modules/backup, and the worker's IAM grant in modules/compute.
  db_backup_prefix             = var.db_backup_prefix
  archive_audit_prefix         = var.archive_audit_prefix
  backup_deep_archive_min_days = var.backup_deep_archive_min_days
  tags                         = local.tags
}

module "database" {
  source = "./modules/database"

  name                  = local.name
  db_subnet_group_name  = module.network.db_subnet_group_name
  security_group_id     = module.network.db_security_group_id
  engine_version        = var.db_engine_version
  instance_class        = var.db_instance_class
  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_max_allocated_storage
  multi_az              = var.db_multi_az
  backup_retention_days = var.db_backup_retention_days
  backup_window         = var.db_backup_window
  maintenance_window    = var.db_maintenance_window
  deletion_protection   = var.db_deletion_protection
  performance_insights  = var.db_performance_insights
  log_min_duration_ms   = var.db_log_min_duration_ms
  alarm_actions         = [module.alerts.topic_arn]
  tags                  = local.tags
}

# The dump path from D10a. It sits after the database and storage because it
# needs the archive bucket and the migrator login, and before compute because
# the worker reads the passphrase it creates.
module "backup" {
  source = "./modules/backup"

  name              = local.name
  region            = var.aws_region
  bucket_archive_id = module.storage.bucket_archive_id
  kms_key_s3_arn    = module.storage.kms_key_arn

  db_backup_prefix        = var.db_backup_prefix
  database_url_secret_arn = module.database.secret_migrator_arn

  keep_half_hourly  = var.backup_keep_half_hourly
  keep_three_hourly = var.backup_keep_three_hourly
  keep_daily        = var.backup_keep_daily
  keep_weekly       = var.backup_keep_weekly
  keep_six_monthly  = var.backup_keep_six_monthly

  max_backup_age_minutes = var.backup_max_age_minutes
  alarm_actions          = [module.alerts.topic_arn]
  tags                   = local.tags
}

module "queue" {
  source = "./modules/queue"

  name               = local.name
  visibility_timeout = var.queue_visibility_timeout
  max_receive_count  = var.queue_max_receive_count
  message_retention  = var.queue_message_retention_seconds
  alarm_actions      = [module.alerts.topic_arn]
  tags               = local.tags
}

module "registry" {
  source = "./modules/registry"

  name = local.name
  tags = local.tags
}

module "compute" {
  source = "./modules/compute"

  name               = local.name
  region             = var.aws_region
  public_subnet_id   = module.network.public_subnet_ids[0]
  private_subnet_ids = module.network.private_subnet_ids

  edge_security_group_id   = module.network.edge_security_group_id
  api_security_group_id    = module.network.api_security_group_id
  worker_security_group_id = module.network.worker_security_group_id
  forum_security_group_id  = module.network.forum_security_group_id

  instance_type_edge   = var.instance_type_edge
  instance_type_api    = var.instance_type_api
  instance_type_worker = var.instance_type_worker
  instance_type_forum  = var.instance_type_forum
  root_volume_size_gb  = var.root_volume_size_gb
  enable_forum         = var.enable_forum

  bucket_uploads_arn = module.storage.bucket_uploads_arn
  bucket_uploads_id  = module.storage.bucket_uploads_id
  bucket_content_arn = module.storage.bucket_content_arn
  bucket_content_id  = module.storage.bucket_content_id
  bucket_forum_arn   = module.storage.bucket_forum_arn
  bucket_forum_id    = module.storage.bucket_forum_id
  bucket_archive_arn = module.storage.bucket_archive_arn
  bucket_archive_id  = module.storage.bucket_archive_id
  kms_key_s3_arn     = module.storage.kms_key_arn
  kms_key_rds_arn    = module.database.kms_key_arn
  ecr_repository_arn = module.registry.repository_arn
  ecr_repository_url = module.registry.repository_url

  app_log_retention_days  = var.app_log_retention_days
  enable_cloudwatch_agent = var.enable_cloudwatch_agent

  db_backup_prefix             = var.db_backup_prefix
  secret_backup_passphrase_arn = module.backup.dump_passphrase_secret_arn

  queue_arn = module.queue.queue_arn
  queue_url = module.queue.queue_url

  secret_api_arn          = module.database.secret_api_arn
  secret_worker_arn       = module.database.secret_worker_arn
  secret_migrator_arn     = module.database.secret_migrator_arn
  secret_forum_api_arn    = module.database.secret_forum_api_arn
  secret_forum_worker_arn = module.database.secret_forum_worker_arn
  secret_master_arn       = module.database.secret_master_arn

  alarm_actions = [module.alerts.topic_arn]
  tags          = local.tags
}

module "maintenance" {
  source = "./modules/maintenance"

  name                    = local.name
  region                  = var.aws_region
  worker_instance_id      = module.compute.worker_instance_id
  migrator_secret_arn     = module.database.secret_migrator_arn
  master_secret_arn       = module.database.secret_master_arn
  api_secret_arn          = module.database.secret_api_arn
  worker_secret_arn       = module.database.secret_worker_arn
  forum_api_secret_arn    = module.database.secret_forum_api_arn
  forum_worker_secret_arn = module.database.secret_forum_worker_arn
  core_database           = module.database.core_database_name
  forum_database          = module.database.forum_database_name
  enable_forum            = var.enable_forum
  container_image         = var.container_image
  admin_oidc_subject      = var.platform_admin_oidc_subject
  admin_email             = var.platform_admin_email
  enable_schedules        = var.enable_schedules
  schedule_expression     = var.maintenance_schedule_expression
  schedule_timezone       = var.maintenance_schedule_timezone
  tags                    = local.tags
}
