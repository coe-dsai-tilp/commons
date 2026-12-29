output "forum_callback_token_arn" {
  value = aws_secretsmanager_secret.forum_callback_token.arn
}

output "forum_callback_token_name" {
  description = "Secret holding FORUM_CALLBACK_TOKEN as {\"token\": ...}. Both the API host and the forum host read it."
  value       = aws_secretsmanager_secret.forum_callback_token.name
}
