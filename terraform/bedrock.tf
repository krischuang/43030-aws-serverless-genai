# Content and sensitive-information controls for the portfolio
# demonstration. Mirrors lib/serverless-genai-stack.ts's createGuardrail()
# exactly, including the input-only restriction Bedrock enforces on
# PROMPT_ATTACK (output_strength must be NONE for that filter type).
resource "aws_bedrock_guardrail" "content_guardrail" {
  count = var.enable_guardrail ? 1 : 0

  name                      = lower("${local.name_prefix}-guardrail")
  description               = "Content and sensitive-information controls for the portfolio demonstration"
  blocked_input_messaging   = "This request was blocked by the content policy and was not sent to the model."
  blocked_outputs_messaging = "The generated response was blocked by the content policy."

  content_policy_config {
    filters_config {
      type            = "HATE"
      input_strength  = "HIGH"
      output_strength = "HIGH"
    }
    filters_config {
      type            = "VIOLENCE"
      input_strength  = "HIGH"
      output_strength = "HIGH"
    }
    filters_config {
      type            = "SEXUAL"
      input_strength  = "HIGH"
      output_strength = "HIGH"
    }
    filters_config {
      type            = "INSULTS"
      input_strength  = "MEDIUM"
      output_strength = "MEDIUM"
    }
    filters_config {
      type            = "MISCONDUCT"
      input_strength  = "MEDIUM"
      output_strength = "MEDIUM"
    }
    filters_config {
      type            = "PROMPT_ATTACK"
      input_strength  = "HIGH"
      output_strength = "NONE"
    }
  }

  sensitive_information_policy_config {
    pii_entities_config {
      type   = "AWS_ACCESS_KEY"
      action = "BLOCK"
    }
    pii_entities_config {
      type   = "AWS_SECRET_KEY"
      action = "BLOCK"
    }
    pii_entities_config {
      type   = "PASSWORD"
      action = "BLOCK"
    }
    pii_entities_config {
      type   = "CREDIT_DEBIT_CARD_NUMBER"
      action = "BLOCK"
    }
    pii_entities_config {
      type   = "EMAIL"
      action = "ANONYMIZE"
    }
    pii_entities_config {
      type   = "PHONE"
      action = "ANONYMIZE"
    }
  }

  tags = local.common_tags
}

# A guardrail must be published to an immutable version before it can be
# referenced by the Lambda's bedrock:ApplyGuardrail permission, exactly as
# CfnGuardrailVersion does in the CDK stack.
resource "aws_bedrock_guardrail_version" "content_guardrail_version" {
  count = var.enable_guardrail ? 1 : 0

  guardrail_arn = aws_bedrock_guardrail.content_guardrail[0].guardrail_arn
  description   = "Immutable version consumed by the generate Lambda"
}
