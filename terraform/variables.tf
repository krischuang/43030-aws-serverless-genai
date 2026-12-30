# Every variable below has the same name and default as the matching key in
# ../cdk.json, so this Terraform configuration and the CDK stack provision an
# equivalent service from the same settings. Override with -var or a .tfvars
# file exactly as cdk.json context keys are overridden with -c.

variable "project_name" {
  type        = string
  default     = "43030-ServerlessGenAI"
  description = "Tag and resource-name prefix."
}

variable "environment_name" {
  type        = string
  default     = "dev"
  description = "API stage name and resource-name suffix."
}

variable "bedrock_model_id" {
  type        = string
  default     = "apac.amazon.nova-micro-v1:0"
  description = "Bedrock foundation model id or cross-region inference profile id to invoke."
}

variable "bedrock_max_output_tokens" {
  type        = number
  default     = 400
  description = "Conservative generation ceiling passed to the Converse API."
}

variable "bedrock_temperature" {
  type        = number
  default     = 0.2
  description = "Low variability for reproducible evaluation."
}

variable "max_prompt_length" {
  type        = number
  default     = 2000
  description = "Maximum accepted prompt length, enforced by both the API Gateway request model and the Lambda handler."
}

variable "record_ttl_days" {
  type        = number
  default     = 7
  description = "DynamoDB record lifetime before TTL expiry."
}

variable "enable_guardrail" {
  type        = bool
  default     = true
  description = "Provision a Bedrock guardrail and apply it to every model invocation."
}

variable "log_retention_days" {
  type        = number
  default     = 7
  description = "CloudWatch Logs retention for both Lambda log groups and the API access log group."
}

variable "api_throttle_rate_limit" {
  type        = number
  default     = 5
  description = "Steady-state requests per second allowed on the API stage."
}

variable "api_throttle_burst_limit" {
  type        = number
  default     = 10
  description = "Burst capacity allowed on the API stage."
}

variable "mock_bedrock" {
  type        = bool
  default     = false
  description = "When true, the Lambda environment flag MOCK_BEDROCK is set and no Bedrock IAM permissions are granted, matching the CDK stack's mock mode."
}
