output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}

output "database_subnet_ids" {
  value = aws_subnet.database[*].id
}

output "edge_security_group_id" {
  value = aws_security_group.edge.id
}

output "api_security_group_id" {
  value = aws_security_group.api.id
}

output "worker_security_group_id" {
  value = aws_security_group.worker.id
}

output "forum_security_group_id" {
  value = aws_security_group.forum.id
}

output "db_security_group_id" {
  value = aws_security_group.db.id
}

output "db_subnet_group_name" {
  value = aws_db_subnet_group.this.name
}

output "flow_log_group_name" {
  value = aws_cloudwatch_log_group.flow.name
}

output "s3_vpc_endpoint_id" {
  description = "Gateway endpoint the bucket policies require."
  value       = aws_vpc_endpoint.s3.id
}
