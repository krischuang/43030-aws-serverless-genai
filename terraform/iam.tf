data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# ----------------------------------------------------------- generate role
# One execution role per function, each with the single DynamoDB action it
# actually needs, matching table.grant(fn, 'dynamodb:<Action>') in the CDK
# stack rather than the broader grantWriteData / grantReadData helpers.
resource "aws_iam_role" "generate_function" {
  name               = "${local.name_prefix}-generate-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
  tags               = local.common_tags
}

resource "aws_cloudwatch_log_group" "generate_function" {
  name              = "/aws/lambda/${local.name_prefix}-generate"
  retention_in_days = var.log_retention_days
  tags              = local.common_tags
}

data "aws_iam_policy_document" "generate_function" {
  statement {
    sid       = "WriteOwnLogGroup"
    effect    = "Allow"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.generate_function.arn}:*"]
  }

  statement {
    sid       = "ActiveTracing"
    effect    = "Allow"
    actions   = ["xray:PutTraceSegments", "xray:PutTelemetryRecords"]
    resources = ["*"]
  }

  statement {
    sid       = "WriteRequestRecord"
    effect    = "Allow"
    actions   = ["dynamodb:PutItem"]
    resources = [aws_dynamodb_table.request_table.arn]
  }

  dynamic "statement" {
    for_each = var.mock_bedrock ? [] : [1]
    content {
      sid       = "InvokeConfiguredBedrockModel"
      effect    = "Allow"
      actions   = ["bedrock:InvokeModel"]
      resources = local.bedrock_model_resource_arns
    }
  }

  dynamic "statement" {
    for_each = (!var.mock_bedrock && var.enable_guardrail) ? [1] : []
    content {
      sid       = "ApplyConfiguredGuardrail"
      effect    = "Allow"
      actions   = ["bedrock:ApplyGuardrail"]
      resources = [aws_bedrock_guardrail.content_guardrail[0].guardrail_arn]
    }
  }
}

resource "aws_iam_role_policy" "generate_function" {
  name   = "${local.name_prefix}-generate-policy"
  role   = aws_iam_role.generate_function.id
  policy = data.aws_iam_policy_document.generate_function.json
}

# --------------------------------------------------------- get-request role
resource "aws_iam_role" "get_request_function" {
  name               = "${local.name_prefix}-get-request-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
  tags               = local.common_tags
}

resource "aws_cloudwatch_log_group" "get_request_function" {
  name              = "/aws/lambda/${local.name_prefix}-get-request"
  retention_in_days = var.log_retention_days
  tags              = local.common_tags
}

data "aws_iam_policy_document" "get_request_function" {
  statement {
    sid       = "WriteOwnLogGroup"
    effect    = "Allow"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.get_request_function.arn}:*"]
  }

  statement {
    sid       = "ActiveTracing"
    effect    = "Allow"
    actions   = ["xray:PutTraceSegments", "xray:PutTelemetryRecords"]
    resources = ["*"]
  }

  statement {
    sid       = "ReadRequestRecord"
    effect    = "Allow"
    actions   = ["dynamodb:GetItem"]
    resources = [aws_dynamodb_table.request_table.arn]
  }
}

resource "aws_iam_role_policy" "get_request_function" {
  name   = "${local.name_prefix}-get-request-policy"
  role   = aws_iam_role.get_request_function.id
  policy = data.aws_iam_policy_document.get_request_function.json
}

# --------------------------------------------------- API Gateway -> CloudWatch
# Account-level role required for stage access logging. This is an
# account-wide setting, the same caveat documented in ../docs/security.md
# for the CDK stack's cloudWatchRole: true.
data "aws_iam_policy_document" "apigateway_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["apigateway.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "apigateway_cloudwatch" {
  name               = "${local.name_prefix}-apigateway-cloudwatch-role"
  assume_role_policy = data.aws_iam_policy_document.apigateway_assume_role.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy_attachment" "apigateway_cloudwatch" {
  role       = aws_iam_role.apigateway_cloudwatch.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
}

resource "aws_api_gateway_account" "this" {
  cloudwatch_role_arn = aws_iam_role.apigateway_cloudwatch.arn
}
