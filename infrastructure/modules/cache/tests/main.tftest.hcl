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
    condition     = aws_elasticache_replication_group.this.transit_encryption_enabled && aws_elasticache_replication_group.this.num_cache_clusters == 1
    error_message = "Dev must be encrypted and have one node"
  }
}

run "prod" {
  command = plan
  variables {
    environment = "prod"
  }
  assert {
    condition     = aws_elasticache_replication_group.this.multi_az_enabled && aws_elasticache_replication_group.this.num_cache_clusters == 2
    error_message = "Prod must survive the loss of a zone"
  }
}
