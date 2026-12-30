# On-demand billing so an idle stack costs nothing; server-side encryption
# with the AWS managed key (no monthly key charge, matching the CDK stack's
# dynamodb.TableEncryption.AWS_MANAGED); TTL so demonstration records expire
# automatically. Point-in-time recovery is intentionally disabled, the table
# holds disposable demo data only.
resource "aws_dynamodb_table" "request_table" {
  name         = "${local.name_prefix}-RequestTable"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "requestId"

  attribute {
    name = "requestId"
    type = "S"
  }

  server_side_encryption {
    enabled = true
  }

  ttl {
    attribute_name = "ttl"
    enabled        = true
  }

  point_in_time_recovery {
    enabled = false
  }

  tags = local.common_tags
}
