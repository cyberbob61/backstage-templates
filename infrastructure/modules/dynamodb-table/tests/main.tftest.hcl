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
  key         = "id"
}

run "dev" {
  command = plan
  assert {
    condition     = aws_dynamodb_table.this.point_in_time_recovery[0].enabled && length(aws_dynamodb_table.this.attribute) == 1 && length(aws_dynamodb_table.this.ttl) == 0
    error_message = "Backups must be on and only the key declared"
  }
}

run "prod_with_everything" {
  command = plan
  variables {
    environment      = "prod"
    sort_key         = "created"
    expire_attribute = "expires"
  }
  assert {
    condition     = aws_dynamodb_table.this.deletion_protection_enabled && length(aws_dynamodb_table.this.attribute) == 2
    error_message = "Prod must be protected and have both keys"
  }
}
