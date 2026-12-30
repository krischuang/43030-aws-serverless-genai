resource "aws_cloudwatch_log_group" "api_access_logs" {
  name              = "/aws/apigateway/${local.name_prefix}-access-logs"
  retention_in_days = var.log_retention_days
  tags              = local.common_tags
}

resource "aws_api_gateway_rest_api" "this" {
  name        = local.name_prefix
  description = "IAM-authorised REST API for the serverless generative AI request service"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = local.common_tags
}

resource "aws_api_gateway_model" "generate_request" {
  rest_api_id  = aws_api_gateway_rest_api.this.id
  name         = "GenerateRequest"
  content_type = "application/json"

  schema = jsonencode({
    "$schema"            = "http://json-schema.org/draft-04/schema#"
    title                = "GenerateRequest"
    type                 = "object"
    required             = ["prompt"]
    additionalProperties = false
    properties = {
      prompt = {
        type      = "string"
        minLength = 3
        maxLength = var.max_prompt_length
      }
    }
  })
}

resource "aws_api_gateway_request_validator" "generate" {
  name                        = "validate-generate-body"
  rest_api_id                 = aws_api_gateway_rest_api.this.id
  validate_request_body       = true
  validate_request_parameters = true
}

# ------------------------------------------------------------- POST /generate
resource "aws_api_gateway_resource" "generate" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "generate"
}

resource "aws_api_gateway_method" "generate_post" {
  rest_api_id          = aws_api_gateway_rest_api.this.id
  resource_id          = aws_api_gateway_resource.generate.id
  http_method          = "POST"
  authorization        = "AWS_IAM"
  request_validator_id = aws_api_gateway_request_validator.generate.id

  request_models = {
    "application/json" = aws_api_gateway_model.generate_request.name
  }
}

resource "aws_api_gateway_integration" "generate_post" {
  rest_api_id             = aws_api_gateway_rest_api.this.id
  resource_id             = aws_api_gateway_resource.generate.id
  http_method             = aws_api_gateway_method.generate_post.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.generate.invoke_arn
}

resource "aws_api_gateway_method_response" "generate_post" {
  for_each    = toset(["200", "400", "422", "502"])
  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.generate.id
  http_method = aws_api_gateway_method.generate_post.http_method
  status_code = each.value
}

resource "aws_lambda_permission" "generate_invoke" {
  statement_id  = "AllowAPIGatewayInvokeGenerate"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.generate.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this.execution_arn}/*/${aws_api_gateway_method.generate_post.http_method}${aws_api_gateway_resource.generate.path}"
}

# --------------------------------------------------- GET /requests/{requestId}
resource "aws_api_gateway_resource" "requests" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "requests"
}

resource "aws_api_gateway_resource" "request_by_id" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.requests.id
  path_part   = "{requestId}"
}

resource "aws_api_gateway_method" "get_request" {
  rest_api_id          = aws_api_gateway_rest_api.this.id
  resource_id          = aws_api_gateway_resource.request_by_id.id
  http_method          = "GET"
  authorization        = "AWS_IAM"
  request_validator_id = aws_api_gateway_request_validator.generate.id

  request_parameters = {
    "method.request.path.requestId" = true
  }
}

resource "aws_api_gateway_integration" "get_request" {
  rest_api_id             = aws_api_gateway_rest_api.this.id
  resource_id             = aws_api_gateway_resource.request_by_id.id
  http_method             = aws_api_gateway_method.get_request.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.get_request.invoke_arn
}

resource "aws_api_gateway_method_response" "get_request" {
  for_each    = toset(["200", "400", "404"])
  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.request_by_id.id
  http_method = aws_api_gateway_method.get_request.http_method
  status_code = each.value
}

resource "aws_lambda_permission" "get_request_invoke" {
  statement_id  = "AllowAPIGatewayInvokeGetRequest"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.get_request.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this.execution_arn}/*/${aws_api_gateway_method.get_request.http_method}/requests/*"
}

# ----------------------------------------------------- deployment and stage
resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id

  # Forces a new deployment whenever any part of the API definition changes,
  # since API Gateway deployments are otherwise immutable snapshots.
  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_resource.generate.id,
      aws_api_gateway_method.generate_post.id,
      aws_api_gateway_integration.generate_post.id,
      aws_api_gateway_resource.request_by_id.id,
      aws_api_gateway_method.get_request.id,
      aws_api_gateway_integration.get_request.id,
      aws_api_gateway_model.generate_request.id,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.generate_post,
    aws_api_gateway_integration.get_request,
  ]
}

resource "aws_api_gateway_stage" "this" {
  rest_api_id          = aws_api_gateway_rest_api.this.id
  deployment_id        = aws_api_gateway_deployment.this.id
  stage_name           = var.environment_name
  xray_tracing_enabled = true

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_access_logs.arn
    format = jsonencode({
      requestId        = "$context.requestId"
      httpMethod       = "$context.httpMethod"
      resourcePath     = "$context.resourcePath"
      status           = "$context.status"
      responseLatency  = "$context.responseLatency"
      callerAccount    = "$context.identity.accountId"
      integrationError = "$context.integrationErrorMessage"
    })
  }

  depends_on = [aws_api_gateway_account.this]
  tags       = local.common_tags
}

# Equivalent to deployOptions on the CDK RestApi: per-stage throttling,
# metrics and INFO-level execution logging, with data tracing explicitly
# left off, it would write full request and response bodies, placing user
# prompts in CloudWatch Logs.
resource "aws_api_gateway_method_settings" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  stage_name  = aws_api_gateway_stage.this.stage_name
  method_path = "*/*"

  settings {
    metrics_enabled        = true
    logging_level          = "INFO"
    data_trace_enabled     = false
    throttling_rate_limit  = var.api_throttle_rate_limit
    throttling_burst_limit = var.api_throttle_burst_limit
  }
}
