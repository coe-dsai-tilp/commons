output "edge_instance_id" { value = aws_instance.edge.id }
output "edge_public_ip" { value = aws_eip.edge.public_ip }
output "api_instance_id" { value = aws_instance.api.id }
output "worker_instance_id" { value = aws_instance.worker.id }
output "forum_instance_id" {
  value = var.enable_forum ? aws_instance.forum[0].id : ""
}
output "instance_role_arns" {
  value = { for k, r in aws_iam_role.service : k => r.arn }
}
output "ami_id" { value = data.aws_ami.al2023.id }
output "session_preferences_document" { value = aws_ssm_document.session_preferences.name }
output "ssm_session_log_group" { value = aws_cloudwatch_log_group.ssm_sessions.name }
