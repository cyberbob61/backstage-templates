# ${{ values.description }}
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
    key          = "platform/${{ values.name }}.tfstate"
    region       = "${{ values.region }}"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region              = "${{ values.region }}"
  allowed_account_ids = ["${{ values.account }}"]
  {%- if values.role %}
  assume_role {
    role_arn = "${{ values.role }}"
  }
  {%- endif %}
}

locals {
  name   = "${{ values.name }}"
  prefix = "${{ values.prefix }}"
  owner  = "${{ values.owner }}"
  {%- for key, value in values.settings %}

  ${{ key }} = ${{ value | dump }}
  {%- endfor %}
}

# Nothing is created yet.
{%- for item in values.todo %}
# TODO: ${{ item }}
{%- endfor %}
