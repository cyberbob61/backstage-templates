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
  repository  = "acme/docs"
}

run "private_bucket" {
  command = plan
  assert {
    condition     = aws_s3_bucket_public_access_block.this.restrict_public_buckets && aws_cloudfront_distribution.this.default_cache_behavior[0].viewer_protocol_policy == "redirect-to-https"
    error_message = "Files must be reachable only through CloudFront and HTTPS"
  }
  assert {
    condition     = length(aws_cloudfront_distribution.this.custom_error_response) == 0
    error_message = "Missing pages must stay missing by default"
  }
}

run "only_the_main_branch_uploads" {
  command = plan
  assert {
    condition = alltrue(flatten([
      for c in data.aws_iam_policy_document.trust.statement[0].condition : [for v in c.values : endswith(v, ":ref:refs/heads/main")] if endswith(c.variable, ":sub")
    ]))
    error_message = "Only the main branch may upload"
  }
}

run "wrong_repository" {
  command = plan
  variables {
    repository = "acme/*/x"
  }
  expect_failures = [var.repository]
}
