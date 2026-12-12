locals {
  full_name = "${var.prefix}-${var.environment}-${var.name}"
  tags = {
    Name        = local.full_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
}

# Only the empty secret. The value is entered in AWS and never gets into Git, the portal or the Terraform state.
resource "aws_secretsmanager_secret" "this" {
  name                    = local.full_name
  recovery_window_in_days = var.environment == "prod" ? 30 : 7
  tags                    = local.tags
}
