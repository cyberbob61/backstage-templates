locals {
  full_name = "${var.prefix}-${var.environment}-${var.name}"
  tags = {
    Name        = local.full_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
  log_days = var.environment == "prod" ? 90 : 14
  memory   = { small = 256, medium = 1024, large = 2048 }[var.size]
  language = {
    node = {
      runtime = "nodejs24.x"
      handler = "src/lambda.handler"
      file    = "src/lambda.mjs"
      code    = "export const handler = async () => ({ statusCode: 503, body: 'No code yet' });\n"
    }
    python = {
      runtime = "python3.14"
      handler = "app.lambda_function.handler"
      file    = "app/lambda_function.py"
      code    = "def handler(event, context):\n    return {\"statusCode\": 503, \"body\": \"No code yet\"}\n"
    }
  }[var.language]
  owner_name      = split("/", var.repository)[0]
  repository_name = split("/", var.repository)[1]
}

# The first code only answers that there is nothing yet. The repository of the function replaces it.
data "archive_file" "first" {
  type        = "zip"
  output_path = "${path.root}/.terraform/${local.full_name}.zip"
  source {
    filename = local.language.file
    content  = local.language.code
  }
}

resource "aws_cloudwatch_log_group" "function" {
  name              = "/aws/lambda/${local.full_name}"
  retention_in_days = local.log_days
  tags              = local.tags
}

data "aws_iam_policy_document" "lambda" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# The rights of the code. The template "Access to AWS resources" adds more.
resource "aws_iam_role" "function" {
  name               = local.full_name
  assume_role_policy = data.aws_iam_policy_document.lambda.json
  tags               = local.tags
}

data "aws_iam_policy_document" "logs" {
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.function.arn}:*"]
  }
}

resource "aws_iam_role_policy" "logs" {
  name   = "logs"
  role   = aws_iam_role.function.id
  policy = data.aws_iam_policy_document.logs.json
}

resource "aws_iam_role_policy_attachment" "network" {
  count      = var.network == null ? 0 : 1
  role       = aws_iam_role.function.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_security_group" "this" {
  count       = var.network == null ? 0 : 1
  name        = "${local.full_name}-lambda"
  description = "Function ${local.full_name}"
  vpc_id      = var.network.vpc_id
  tags        = local.tags
}

resource "aws_vpc_security_group_egress_rule" "this" {
  count             = var.network == null ? 0 : 1
  security_group_id = aws_security_group.this[0].id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_lambda_function" "this" {
  function_name = local.full_name
  role          = aws_iam_role.function.arn
  runtime       = local.language.runtime
  handler       = local.language.handler
  architectures = ["arm64"]
  memory_size   = local.memory
  # API Gateway does not wait longer than 30 seconds.
  timeout  = 29
  filename = data.archive_file.first.output_path
  tags     = local.tags

  dynamic "vpc_config" {
    for_each = var.network == null ? [] : [var.network]
    content {
      subnet_ids         = vpc_config.value.subnet_ids
      security_group_ids = [aws_security_group.this[0].id]
    }
  }

  logging_config {
    log_format = "JSON"
    log_group  = aws_cloudwatch_log_group.function.name
  }

  # The code belongs to the repository of the function.
  lifecycle {
    ignore_changes = [filename, source_code_hash]
  }

  depends_on = [aws_iam_role_policy.logs, aws_iam_role_policy_attachment.network]
}

resource "aws_cloudwatch_log_group" "api" {
  name              = "/aws/apigateway/${local.full_name}"
  retention_in_days = local.log_days
  tags              = local.tags
}

resource "aws_apigatewayv2_api" "this" {
  name          = local.full_name
  protocol_type = "HTTP"
  tags          = local.tags
}

resource "aws_apigatewayv2_integration" "this" {
  api_id                 = aws_apigatewayv2_api.this.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.this.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "this" {
  api_id    = aws_apigatewayv2_api.this.id
  route_key = "$default"
  target    = "integrations/${aws_apigatewayv2_integration.this.id}"
}

resource "aws_apigatewayv2_stage" "this" {
  api_id      = aws_apigatewayv2_api.this.id
  name        = "$default"
  auto_deploy = true
  tags        = local.tags

  # Protects from a flood of requests and from its bill.
  default_route_settings {
    throttling_rate_limit  = var.environment == "prod" ? 500 : 50
    throttling_burst_limit = var.environment == "prod" ? 1000 : 100
  }

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api.arn
    format = jsonencode({
      time    = "$context.requestTime"
      ip      = "$context.identity.sourceIp"
      method  = "$context.httpMethod"
      path    = "$context.path"
      status  = "$context.status"
      latency = "$context.responseLatency"
      error   = "$context.integrationErrorMessage"
    })
  }
}

resource "aws_lambda_permission" "this" {
  statement_id  = "api"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.this.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.this.execution_arn}/*/*"
}

# The role that GitHub Actions takes to update the code.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    # Repositories created since July 2026 also have numbers in the subject.
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.repository}:ref:refs/heads/main",
        "repo:${local.owner_name}@*/${local.repository_name}@*:ref:refs/heads/main",
      ]
    }
  }
}

# The workflow finds the function by the name of this role.
resource "aws_iam_role" "deploy" {
  name               = "${local.full_name}-deploy"
  assume_role_policy = data.aws_iam_policy_document.trust.json
  tags               = local.tags
}

data "aws_iam_policy_document" "deploy" {
  statement {
    actions   = ["lambda:UpdateFunctionCode", "lambda:GetFunction", "lambda:GetFunctionConfiguration"]
    resources = [aws_lambda_function.this.arn]
  }
}

resource "aws_iam_role_policy" "deploy" {
  name   = "deploy"
  role   = aws_iam_role.deploy.id
  policy = data.aws_iam_policy_document.deploy.json
}
