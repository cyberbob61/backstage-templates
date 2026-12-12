locals {
  full_name = "${var.prefix}-${var.environment}-${var.name}"
  tags = {
    Name        = local.full_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
}

resource "aws_dynamodb_table" "this" {
  name                        = local.full_name
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = var.key
  range_key                   = var.sort_key == "" ? null : var.sort_key
  deletion_protection_enabled = var.environment == "prod"
  tags                        = local.tags

  # Only the keys are declared, other attributes need no schema.
  dynamic "attribute" {
    for_each = toset(compact([var.key, var.sort_key]))
    content {
      name = attribute.value
      type = "S"
    }
  }

  dynamic "ttl" {
    for_each = var.expire_attribute == "" ? [] : [var.expire_attribute]
    content {
      attribute_name = ttl.value
      enabled        = true
    }
  }

  # Restores the table to any second of the last 35 days. The table is always encrypted by AWS.
  point_in_time_recovery {
    enabled = true
  }
}
