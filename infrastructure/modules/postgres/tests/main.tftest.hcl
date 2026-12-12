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
  network     = { vpc_id = "vpc-1", vpc_cidr = "10.0.0.0/16", subnet_ids = ["a", "b"] }
}

run "dev" {
  command = plan
  assert {
    condition     = aws_db_instance.this.storage_encrypted && !aws_db_instance.this.publicly_accessible && !aws_db_instance.this.multi_az
    error_message = "Dev must be encrypted, private and in one zone"
  }
}

run "prod" {
  command = plan
  variables {
    environment = "prod"
    size        = "large"
  }
  assert {
    condition     = aws_db_instance.this.multi_az && aws_db_instance.this.deletion_protection && aws_db_instance.this.backup_retention_period == 30
    error_message = "Prod must have a standby, protection and 30 days of backups"
  }
}

run "wrong_size" {
  command = plan
  variables {
    size = "huge"
  }
  expect_failures = [var.size]
}
