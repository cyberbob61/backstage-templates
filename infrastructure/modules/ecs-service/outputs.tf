output "info" {
  value = {
    address = "https://${var.name}.${var.ecs.domain}"
    logs    = aws_cloudwatch_log_group.this.name
  }
}

output "role_name" {
  description = "Role of the running application, for the module service-access."
  value       = aws_iam_role.application.name
}
