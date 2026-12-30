data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  name_prefix = "${var.project_name}-${var.environment_name}"

  common_tags = {
    Project     = var.project_name
    Purpose     = "ProfessionalLearning"
    Environment = var.environment_name
    ManagedBy   = "Terraform"
  }

  # Mirrors lib/bedrock-permissions.ts exactly: a foundation model id has two
  # dot-separated segments ("amazon.nova-micro-v1:0"), a cross-region
  # inference profile id has three or more ("apac.amazon.nova-micro-v1:0").
  # Both ARN shapes are granted when it is an inference profile, since the
  # profile fans out to the underlying foundation model in any region of its
  # geography.
  bedrock_model_segments       = split(".", var.bedrock_model_id)
  bedrock_is_inference_profile = length(local.bedrock_model_segments) >= 3
  bedrock_base_model_id = local.bedrock_is_inference_profile ? join(
    ".", slice(local.bedrock_model_segments, 1, length(local.bedrock_model_segments))
  ) : var.bedrock_model_id

  bedrock_foundation_model_arn = local.bedrock_is_inference_profile ? (
    "arn:${data.aws_partition.current.partition}:bedrock:*::foundation-model/${local.bedrock_base_model_id}"
    ) : (
    "arn:${data.aws_partition.current.partition}:bedrock:${data.aws_region.current.name}::foundation-model/${local.bedrock_base_model_id}"
  )

  bedrock_inference_profile_arn = "arn:${data.aws_partition.current.partition}:bedrock:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:inference-profile/${var.bedrock_model_id}"

  bedrock_model_resource_arns = local.bedrock_is_inference_profile ? [
    local.bedrock_foundation_model_arn,
    local.bedrock_inference_profile_arn,
  ] : [local.bedrock_foundation_model_arn]

  log_retention_days_supported = [1, 3, 5, 7, 14, 30, 90]
}

# Fails fast with the same message shape as resolveRetention() in
# lib/serverless-genai-stack.ts rather than letting AWS reject an
# unsupported retention value later.
resource "terraform_data" "validate_log_retention" {
  lifecycle {
    precondition {
      condition     = contains(local.log_retention_days_supported, var.log_retention_days)
      error_message = "Unsupported log_retention_days \"${var.log_retention_days}\". Use one of: ${join(", ", local.log_retention_days_supported)}"
    }
  }
}
