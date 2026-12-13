# Runs without AWS: terraform init -backend=false && terraform test
mock_provider "aws" {
  override_during = plan
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_data "aws_lb" {
    defaults = { arn = "arn:aws:elasticloadbalancing:eu-central-1:123456789012:loadbalancer/app/dev/1", security_groups = ["sg-1"] }
  }
  mock_data "aws_lb_listener" {
    defaults = { arn = "arn:aws:elasticloadbalancing:eu-central-1:123456789012:listener/app/dev/1/2" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::123456789012:role/test" }
  }
  mock_resource "aws_lb_target_group" {
    defaults = { arn = "arn:aws:elasticloadbalancing:eu-central-1:123456789012:targetgroup/test/1" }
  }
}

variables {
  name        = "orders"
  environment = "dev"
  owner       = "payments"
  network     = { vpc_id = "vpc-1", vpc_cidr = "10.0.0.0/16", subnet_ids = ["subnet-1", "subnet-2"] }
  ecs         = { cluster = "dev", load_balancer = "dev", domain = "dev.acme.com" }
  image       = "ghcr.io/acme/orders:1.4.0"
}

run "dev" {
  command = plan
  assert {
    condition     = aws_appautoscaling_target.this.min_capacity == 1 && length(aws_iam_role_policy.registry) == 0
    error_message = "One copy and a public registry in development"
  }
  assert {
    condition     = [for r in aws_vpc_security_group_ingress_rule.this : r.referenced_security_group_id] == ["sg-1"]
    error_message = "Only the load balancer may call the application"
  }
  assert {
    condition     = !contains(keys(jsondecode(aws_ecs_task_definition.this.container_definitions)[0]), "repositoryCredentials")
    error_message = "A public registry needs no login"
  }
}

run "prod" {
  command = plan
  variables {
    environment = "prod"
    ecs = {
      cluster         = "prod"
      load_balancer   = "prod"
      domain          = "acme.com"
      registry_secret = "arn:aws:secretsmanager:eu-central-1:123456789012:secret:registry"
    }
  }
  assert {
    condition     = aws_appautoscaling_target.this.min_capacity == 2 && length(aws_iam_role_policy.registry) == 1
    error_message = "Two copies and a login for the private registry"
  }
}

run "longest_name" {
  command = plan
  variables {
    environment = "prod"
    name        = "twenty-letters-name1"
    port        = 65535
  }
  assert {
    condition     = length(aws_lb_target_group.this.name) <= 32
    error_message = "The name of a target group must fit into 32 characters"
  }
}

run "restart" {
  command = plan
  variables {
    restart = "a1b2c3d4"
  }
  assert {
    condition     = aws_ecs_service.this.force_new_deployment && aws_ecs_service.this.triggers.restart == "a1b2c3d4"
    error_message = "A new value must start the copies again"
  }
}
