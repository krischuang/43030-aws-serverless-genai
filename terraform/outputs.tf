# Mirrors every CfnOutput in lib/serverless-genai-stack.ts. Account-identifying
# values are deliberately not exported here either.
output "api_base_url" {
  value       = aws_api_gateway_stage.this.invoke_url
  description = "Base URL of the IAM-authorised REST API."
}

output "generate_endpoint" {
  value       = "${aws_api_gateway_stage.this.invoke_url}/generate"
  description = "POST endpoint for prompt generation."
}

output "request_table_name" {
  value       = aws_dynamodb_table.request_table.name
  description = "DynamoDB table holding request records."
}

output "generate_function_name" {
  value       = aws_lambda_function.generate.function_name
  description = "Lambda function handling POST /generate."
}

output "bedrock_model_id" {
  value       = var.bedrock_model_id
  description = "Configured Bedrock model or inference profile id."
}

output "bedrock_mode" {
  value       = var.mock_bedrock ? "mock" : "live"
  description = "Whether the Lambda calls Bedrock or returns mock output."
}

output "guardrail_enabled" {
  value       = var.enable_guardrail
  description = "Whether a Bedrock guardrail is attached to model invocations."
}
