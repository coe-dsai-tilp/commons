output "migration_document_name" { value = aws_ssm_document.migrate.name }
output "maintenance_document_name" { value = aws_ssm_document.maintenance.name }
output "scheduler_role_arn" { value = aws_iam_role.scheduler.arn }
output "maintenance_schedule_arn" {
  value = var.enable_schedules ? aws_scheduler_schedule.maintenance[0].arn : ""
}
