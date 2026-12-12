# Shared settings of the prod environment. Every other file here is one resource ordered in the portal.
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    bucket       = "CHANGE-ME-terraform-state"
    key          = "prod/terraform.tfstate"
    region       = "eu-central-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "eu-central-1"
}

locals {
  environment = "prod"
  # Goes first in the names, S3 names must be unique across all of AWS.
  prefix = "CHANGE-ME"
  # EKS cluster with the applications of this environment.
  cluster = "prod"
  # ECS cluster and Application Load Balancer, only for applications in ECS. Addresses look like <name>.<domain>.
  ecs = {
    cluster       = "prod"
    load_balancer = "prod"
    domain        = "prod.CHANGE-ME.com"
    # For a private registry: registry_secret = "<ARN of a secret with its login>"
  }
  network = {
    vpc_id     = data.aws_vpc.this.id
    vpc_cidr   = data.aws_vpc.this.cidr_block
    subnet_ids = data.aws_subnets.private.ids
  }
}

# The network is created elsewhere and found by tags.
data "aws_vpc" "this" {
  tags = { Name = "prod" }
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }
  tags = { Tier = "private" }
}
