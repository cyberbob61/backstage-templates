locals {
  full_name = join("-", compact([var.namespace, var.application]))
  # Names of roles are limited to 64 characters.
  role_name = length(local.full_name) <= 64 ? local.full_name : "${substr(local.full_name, 0, 55)}-${substr(md5(local.full_name), 0, 8)}"
  tags = {
    Name        = local.full_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }

  read = {
    s3-bucket      = ["s3:ListBucket", "s3:GetObject"]
    sqs-queue      = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:ChangeMessageVisibility", "sqs:GetQueueAttributes", "sqs:GetQueueUrl"]
    dynamodb-table = ["dynamodb:DescribeTable", "dynamodb:GetItem", "dynamodb:BatchGetItem", "dynamodb:Query", "dynamodb:Scan"]
    secret         = ["secretsmanager:DescribeSecret", "secretsmanager:GetSecretValue"]
  }
  write = {
    s3-bucket      = ["s3:PutObject", "s3:DeleteObject"]
    sqs-queue      = ["sqs:SendMessage"]
    dynamodb-table = ["dynamodb:PutItem", "dynamodb:UpdateItem", "dynamodb:DeleteItem", "dynamodb:BatchWriteItem"]
    secret         = []
  }
  # Files of a bucket and indexes of a table have their own addresses.
  nested = { s3-bucket = "/*", dynamodb-table = "/index/*" }
}

data "aws_iam_policy_document" "this" {
  dynamic "statement" {
    for_each = var.grants
    content {
      actions = concat(local.read[statement.value.type], var.write ? local.write[statement.value.type] : [])
      resources = concat(
        [statement.value.arn],
        contains(keys(local.nested), statement.value.type) ? ["${statement.value.arn}${local.nested[statement.value.type]}"] : [],
      )
      dynamic "condition" {
        for_each = var.until == null ? [] : [var.until]
        content {
          test     = "DateLessThan"
          variable = "aws:CurrentTime"
          values   = [condition.value]
        }
      }
    }
  }
}

data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  count              = var.role == null ? 1 : 0
  name               = local.role_name
  assume_role_policy = data.aws_iam_policy_document.trust.json
  tags               = local.tags
}

resource "aws_iam_role_policy" "this" {
  name   = "access"
  role   = var.role == null ? aws_iam_role.this[0].id : var.role
  policy = data.aws_iam_policy_document.this.json
}

resource "aws_eks_pod_identity_association" "this" {
  count           = var.role == null ? 1 : 0
  cluster_name    = var.cluster
  namespace       = var.namespace
  service_account = var.application
  role_arn        = aws_iam_role.this[0].arn
  tags            = local.tags
}
