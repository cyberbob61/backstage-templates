# Runs without AWS: terraform init -backend=false && terraform test
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
}

variables {
  environment = "dev"
  owner       = "payments"
  cluster     = "dev"
  namespace   = "demo-dev"
  application = "orders"
  grants = [
    { type = "s3-bucket", arn = "arn:aws:s3:::files" },
    { type = "sqs-queue", arn = "arn:aws:sqs:eu-central-1:123456789012:events" },
  ]
}

run "read_only" {
  command = plan
  assert {
    condition     = !contains(flatten(data.aws_iam_policy_document.this.statement[*].actions), "s3:PutObject")
    error_message = "Reading must not allow writing"
  }
  assert {
    condition     = toset(flatten(data.aws_iam_policy_document.this.statement[*].resources)) == toset(["arn:aws:s3:::files", "arn:aws:s3:::files/*", "arn:aws:sqs:eu-central-1:123456789012:events"])
    error_message = "Access only to the chosen resources"
  }
}

run "write" {
  command = plan
  variables {
    write = true
  }
  assert {
    condition     = contains(flatten(data.aws_iam_policy_document.this.statement[*].actions), "s3:PutObject")
    error_message = "Writing must be allowed"
  }
}

run "long_names" {
  command = plan
  variables {
    namespace   = "a-very-long-name-of-a-namespace-for-testing-dev"
    application = "a-very-long-name-of-an-application"
  }
  assert {
    condition     = length(aws_iam_role.this[0].name) == 64
    error_message = "The name of a role must fit into 64 characters"
  }
}

run "existing_role" {
  command = plan
  variables {
    cluster   = null
    namespace = null
    role      = "acme-dev-orders"
  }
  assert {
    condition     = length(aws_iam_role.this) == 0 && aws_iam_role_policy.this.role == "acme-dev-orders"
    error_message = "ECS and Lambda keep their own role"
  }
}

run "time_limit" {
  command = plan
  variables {
    until = "2030-01-31T23:59:59Z"
  }
  assert {
    condition     = alltrue([for s in data.aws_iam_policy_document.this.statement : one(s.condition).variable == "aws:CurrentTime"])
    error_message = "Every right must end"
  }
}
