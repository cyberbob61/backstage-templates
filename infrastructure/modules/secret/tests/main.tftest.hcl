# Runs without AWS: terraform init -backend=false && terraform test
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
}

variables {
  name        = "orders"
  prefix      = "acme"
  environment = "dev"
  owner       = "payments"
}

run "empty_secret" {
  command = plan
  assert {
    condition     = aws_secretsmanager_secret.this.name == "acme-dev-orders" && aws_secretsmanager_secret.this.recovery_window_in_days == 7
    error_message = "Wrong name or recovery time"
  }
}
