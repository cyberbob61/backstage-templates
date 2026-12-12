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
  language    = "node"
  repository  = "acme/orders"
}

run "defaults" {
  command = plan
  assert {
    condition     = length(aws_lambda_function.this.vpc_config) == 0 && aws_lambda_function.this.memory_size == 256
    error_message = "A small function outside of the private network is the default"
  }
  assert {
    condition     = aws_apigatewayv2_stage.this.default_route_settings[0].throttling_rate_limit > 0
    error_message = "The number of requests must be limited"
  }
}

run "only_the_main_branch_deploys" {
  command = plan
  assert {
    condition = alltrue(flatten([
      for c in data.aws_iam_policy_document.trust.statement[0].condition : [for v in c.values : endswith(v, ":ref:refs/heads/main")] if endswith(c.variable, ":sub")
    ]))
    error_message = "Only the main branch may deploy"
  }
}

run "private_network" {
  command = plan
  variables {
    language = "python"
    network  = { vpc_id = "vpc-1", vpc_cidr = "10.0.0.0/16", subnet_ids = ["subnet-1", "subnet-2"] }
  }
  assert {
    condition     = length(aws_lambda_function.this.vpc_config[0].subnet_ids) == 2 && length(aws_iam_role_policy_attachment.network) == 1
    error_message = "The function must be in the private network"
  }
}

run "wrong_repository" {
  command = plan
  variables {
    repository = "acme/*/x"
  }
  expect_failures = [var.repository]
}
