terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.70, < 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = ">= 2.4, < 3.0"
    }
  }
}

# Region and credentials are resolved the same way the CDK app resolves them:
# from the standard AWS_REGION / AWS_PROFILE environment, or the active AWS
# CLI configuration. No region is hard-coded here so the same configuration
# can be applied against any account and region, matching bin/app.ts.
provider "aws" {}
