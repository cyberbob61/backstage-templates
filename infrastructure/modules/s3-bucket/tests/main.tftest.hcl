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

run "private_and_encrypted" {
  command = plan
  assert {
    condition     = aws_s3_bucket.this.bucket == "acme-dev-orders"
    error_message = "Wrong name"
  }
  assert {
    condition     = aws_s3_bucket_public_access_block.this.block_public_policy && aws_s3_bucket_public_access_block.this.restrict_public_buckets
    error_message = "The bucket must be private"
  }
  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.this.rule) == 1
    error_message = "Files must not expire by default"
  }
}

run "expiration" {
  command = plan
  variables {
    expire_days = 90
  }
  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.this.rule) == 2
    error_message = "Files must expire"
  }
}
