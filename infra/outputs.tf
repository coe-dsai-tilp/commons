output "vpc_id" {
  description = "The VPC everything runs in."
  value       = module.network.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnets holding the API, the workers and the forum."
  value       = module.network.private_subnet_ids
}

output "database_endpoint" {
  description = "PostgreSQL host:port. Not reachable from outside the VPC."
  value       = "${module.database.endpoint}:${module.database.port}"
}

output "database_name" {
  description = "Core database name."
  value       = module.database.core_database_name
}

output "forum_database_name" {
  description = "Forum database name."
  value       = module.database.forum_database_name
}

output "db_credentials_secret_arns" {
  description = "Secrets Manager ARNs for the database logins. Read the JSON, never copy the password out."
  value = {
    migrator     = module.database.secret_migrator_arn
    api          = module.database.secret_api_arn
    worker       = module.database.secret_worker_arn
    forum_api    = module.database.secret_forum_api_arn
    forum_worker = module.database.secret_forum_worker_arn
    master       = module.database.secret_master_arn
  }
}

output "bucket_names" {
  description = "The six buckets. All private; the public content path is a prefix inside the content bucket. access_logs and logpush are SSE-S3 because the services that write them cannot use the key."
  value = {
    uploads     = module.storage.bucket_uploads_id
    content     = module.storage.bucket_content_id
    forum       = module.storage.bucket_forum_id
    archive     = module.storage.bucket_archive_id
    access_logs = module.storage.bucket_access_logs_id
    logpush     = module.storage.bucket_logpush_id
  }
}

output "queue_url" {
  description = "Job queue URL."
  value       = module.queue.queue_url
}

output "dead_letter_queue_url" {
  description = "Dead-letter queue URL. Anything here needs a human."
  value       = module.queue.dead_letter_queue_url
}

output "instance_ids" {
  description = "Instance ids, for SSM. There is no SSH and no key pair."
  value = {
    edge   = module.compute.edge_instance_id
    api    = module.compute.api_instance_id
    worker = module.compute.worker_instance_id
    forum  = module.compute.forum_instance_id
  }
}

output "edge_public_ip" {
  description = "Elastic IP of the reverse proxy. Point the edge's DNS at this, not the other way round."
  value       = module.compute.edge_public_ip
}

output "migration_gate_document" {
  description = "SSM document that runs the migration gate. Run it before deploying a new version."
  value       = module.maintenance.migration_document_name
}

output "maintenance_document" {
  description = "SSM document the hourly maintenance schedule invokes."
  value       = module.maintenance.maintenance_document_name
}

output "session_preferences_document" {
  description = "SSM Session Manager preferences document. Pass it as --document-name when starting a session, or the session is not logged."
  value       = module.compute.session_preferences_document
}

output "ssm_session_log_group" {
  description = "CloudWatch log group holding every SSM session transcript."
  value       = module.compute.ssm_session_log_group
}

output "image_repository_url" {
  description = "ECR repository the application image is pushed to and pulled from. Push with docker push <url>:<commit>, then set container_image to the same string."
  value       = module.registry.repository_url
}

output "backup_install_document" {
  description = "SSM document that installs the PostgreSQL dump timer on the worker. Run it once after the first apply, and again after any change to the backup module."
  value       = module.backup.install_document_name
}

output "backup_age_alarm" {
  description = "The one backup-age alarm. In ALARM until a dump exists: that is the alarm doing its job on a stack whose timer has not been installed yet."
  value       = module.backup.backup_age_alarm_name
}
