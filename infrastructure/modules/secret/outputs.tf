output "name" {
  value = aws_secretsmanager_secret.this.name
}

output "access" {
  value = { type = "secret", arn = aws_secretsmanager_secret.this.arn }
}
