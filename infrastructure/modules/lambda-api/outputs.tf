output "info" {
  value = {
    address     = aws_apigatewayv2_api.this.api_endpoint
    deploy_role = aws_iam_role.deploy.arn
  }
}

output "role_name" {
  description = "Role of the running code, for the module service-access."
  value       = aws_iam_role.function.name
}
