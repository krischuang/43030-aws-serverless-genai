# Terraform has no equivalent of CDK's NodejsFunction, which bundles the
# TypeScript handler with esbuild as part of `cdk synth`. The same esbuild
# bundling runs here as an explicit pre-step instead: `npm run build:lambda`
# (see ../package.json) compiles src/handlers/generate.ts and
# src/handlers/get-request.ts into dist/generate/index.js and
# dist/get-request/index.js with the same options the CDK stack uses
# (minify, sourcemap, target node22, CJS output). Run that script before
# `terraform plan` or `terraform apply`; see ../README.md section 9a.
data "archive_file" "generate_function" {
  type        = "zip"
  source_dir  = "${path.module}/dist/generate"
  output_path = "${path.module}/dist/generate.zip"
}

data "archive_file" "get_request_function" {
  type        = "zip"
  source_dir  = "${path.module}/dist/get-request"
  output_path = "${path.module}/dist/get-request.zip"
}

locals {
  # Shared across both functions; matches sharedEnvironment in
  # lib/serverless-genai-stack.ts. GUARDRAIL_ID / GUARDRAIL_VERSION are
  # merged in separately below only when the guardrail is enabled.
  lambda_base_environment = {
    TABLE_NAME                = aws_dynamodb_table.request_table.name
    BEDROCK_MODEL_ID          = var.bedrock_model_id
    BEDROCK_MAX_OUTPUT_TOKENS = tostring(var.bedrock_max_output_tokens)
    BEDROCK_TEMPERATURE       = tostring(var.bedrock_temperature)
    MAX_PROMPT_LENGTH         = tostring(var.max_prompt_length)
    RECORD_TTL_DAYS           = tostring(var.record_ttl_days)
    ENVIRONMENT_NAME          = var.environment_name
    LOG_LEVEL                 = "INFO"
    MOCK_BEDROCK              = tostring(var.mock_bedrock)
    NODE_OPTIONS              = "--enable-source-maps"
    # Keep the AWS SDK's own retry behaviour bounded so a Bedrock outage
    # cannot hold the Lambda open for its full timeout.
    AWS_MAX_ATTEMPTS = "2"
  }

  lambda_environment = var.enable_guardrail ? merge(local.lambda_base_environment, {
    GUARDRAIL_ID      = aws_bedrock_guardrail.content_guardrail[0].guardrail_id
    GUARDRAIL_VERSION = aws_bedrock_guardrail_version.content_guardrail_version[0].version
  }) : local.lambda_base_environment
}

resource "aws_lambda_function" "generate" {
  function_name = "${local.name_prefix}-generate"
  description   = "Validates a prompt, invokes Amazon Bedrock and records the result"
  role          = aws_iam_role.generate_function.arn
  handler       = "index.handler"
  runtime       = "nodejs22.x"
  architectures = ["arm64"]
  timeout       = 30
  memory_size   = 512

  filename         = data.archive_file.generate_function.output_path
  source_code_hash = data.archive_file.generate_function.output_base64sha256

  environment {
    variables = local.lambda_environment
  }

  tracing_config {
    mode = "Active"
  }

  depends_on = [
    aws_cloudwatch_log_group.generate_function,
    aws_iam_role_policy.generate_function,
  ]

  tags = local.common_tags
}

resource "aws_lambda_function" "get_request" {
  function_name = "${local.name_prefix}-get-request"
  description   = "Returns a previously stored generation request record"
  role          = aws_iam_role.get_request_function.arn
  handler       = "index.handler"
  runtime       = "nodejs22.x"
  architectures = ["arm64"]
  timeout       = 10
  memory_size   = 256

  filename         = data.archive_file.get_request_function.output_path
  source_code_hash = data.archive_file.get_request_function.output_base64sha256

  environment {
    variables = local.lambda_environment
  }

  tracing_config {
    mode = "Active"
  }

  depends_on = [
    aws_cloudwatch_log_group.get_request_function,
    aws_iam_role_policy.get_request_function,
  ]

  tags = local.common_tags
}
