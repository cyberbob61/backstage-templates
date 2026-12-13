locals {
  full_name = "${var.prefix}-${var.environment}-temp-${var.name}"
  until     = "${var.last_day}T23:59:59Z"
  tags = {
    Name        = local.full_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
}

data "aws_caller_identity" "this" {}

# One person, signed in through IAM Identity Center, and only until the last day.
data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.this.account_id}:root"]
    }
    # Identity Center puts the user name at the end of the id. Only its own roles count:
    # whoever uses another role can choose any name for the session.
    condition {
      test     = "StringLike"
      variable = "aws:userid"
      values   = ["*:${var.person}"]
    }
    condition {
      test     = "ArnLike"
      variable = "aws:PrincipalArn"
      values   = ["arn:aws:iam::${data.aws_caller_identity.this.account_id}:role/aws-reserved/sso.amazonaws.com/*"]
    }
    condition {
      test     = "DateLessThan"
      variable = "aws:CurrentTime"
      values   = [local.until]
    }
  }
}

resource "aws_iam_role" "this" {
  name                 = local.full_name
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  max_session_duration = 3600
  tags                 = local.tags
}

# The rights end at the same time, so a session that is still open stops working too.
module "access" {
  source      = "../service-access"
  environment = var.environment
  owner       = var.owner
  role        = aws_iam_role.this.name
  application = var.name
  write       = var.write
  grants      = var.grants
  until       = local.until
}
