# Runs without AWS: terraform init -backend=false && terraform test
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_resource "aws_sqs_queue" {
    defaults = { arn = "arn:aws:sqs:eu-central-1:123456789012:orders" }
  }
}

variables {
  name        = "orders"
  prefix      = "acme"
  environment = "dev"
  owner       = "payments"
}

run "standard" {
  command = apply
  assert {
    condition     = aws_sqs_queue.this.name == "acme-dev-orders" && aws_sqs_queue.this.sqs_managed_sse_enabled
    error_message = "Wrong name or no encryption"
  }
  assert {
    condition     = jsondecode(aws_sqs_queue.this.redrive_policy).maxReceiveCount == 5
    error_message = "Failed messages must go to the dead-letter queue"
  }
}

run "fifo_names" {
  command = apply
  variables {
    fifo = true
  }
  assert {
    condition     = aws_sqs_queue.this.name == "acme-dev-orders.fifo" && aws_sqs_queue.dead_letter.name == "acme-dev-orders-dead-letter.fifo"
    error_message = "FIFO names must end with .fifo"
  }
}
