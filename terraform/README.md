# Terraform configuration

This directory provisions the same infrastructure as the CDK stack in
`../lib/serverless-genai-stack.ts`: an IAM-authorised REST API backed by two
Lambda functions, a DynamoDB table and an optional Bedrock guardrail, with
CloudWatch alarms and a dashboard. It exists alongside the CDK stack rather
than replacing it, as a second, independently verified implementation of the
same design against the same account.

See section 9a of the root [`README.md`](../README.md) for the full
walkthrough. In short:

```bash
npm ci                 # from the repository root
npm run build:lambda    # bundles both handlers into dist/ with esbuild

cd terraform
terraform init
terraform plan
terraform apply
```

## Why a separate build step

CDK's `NodejsFunction` bundles a TypeScript Lambda handler with esbuild as
part of `cdk synth`. Terraform has no equivalent, so `npm run build:lambda`
(`../scripts/build-lambda.mjs`) runs the same esbuild options by hand before
`terraform plan` or `terraform apply` reads the output through the
`archive_file` data source in `lambda.tf`. Re-run it whenever a handler or a
`src/shared/*` module it depends on changes; Terraform has no way to detect
that on its own, since it only sees the zipped output.

## Variables

Every variable in `variables.tf` has the same name and default as the
matching `cdk.json` context key, listed in section 7 of the root README.
Override the same way `-c key=value` overrides CDK context:

```bash
terraform plan -var="environment_name=staging" -var="bedrock_model_id=amazon.nova-lite-v1:0"
```

## What is intentionally not identical to the CDK stack

- **State.** CDK tracks deployed resources in a CloudFormation stack;
  Terraform tracks them in its own state file. The two are not
  interchangeable, do not deploy both into the same account and region with
  the same `environment_name` at the same time, they would each try to own
  resources that collide on name (the DynamoDB table, the Lambda functions,
  the REST API).
- **Account-level API Gateway CloudWatch role.** Both `cloudWatchRole: true`
  (CDK) and the `aws_api_gateway_account` resource here set the same
  account-wide setting, the same caveat from `../docs/security.md` about
  shared accounts applies to either.
