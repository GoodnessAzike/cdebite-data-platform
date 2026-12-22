# Snowflake reads the raw bucket through an AWS role it assumes: no AWS keys in Snowflake.
# The integration names the role; the role trusts the IAM user and external ID that Snowflake
# reports for the integration.

data "aws_caller_identity" "me" {}

locals {
  raw_bucket          = "cdebite-raw-prod-d605"
  snowflake_role_name = "cdebite-snowflake-raw-read"
  snowflake_role_arn  = "arn:aws:iam::${data.aws_caller_identity.me.account_id}:role/${local.snowflake_role_name}"
  integration         = snowflake_storage_integration_aws.raw.describe_output[0]
}

resource "snowflake_storage_integration_aws" "raw" {
  name                      = "CDEBITE_RAW_S3"
  enabled                   = true
  storage_provider          = "S3"
  storage_allowed_locations = ["s3://${local.raw_bucket}/"]
  storage_aws_role_arn      = local.snowflake_role_arn
}

data "aws_iam_policy_document" "snowflake_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = [local.integration.iam_user_arn]
    }
    # Only this integration: Snowflake's IAM user is shared across its customers.
    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [local.integration.external_id]
    }
  }
}

resource "aws_iam_role" "snowflake" {
  name               = local.snowflake_role_name
  assume_role_policy = data.aws_iam_policy_document.snowflake_trust.json
}

# Read only: list and read the raw bucket. No write, no delete.
data "aws_iam_policy_document" "snowflake_read" {
  statement {
    sid       = "ListRawBucket"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = ["arn:aws:s3:::${local.raw_bucket}"]
  }
  statement {
    sid       = "ReadRawFiles"
    actions   = ["s3:GetObject", "s3:GetObjectVersion"]
    resources = ["arn:aws:s3:::${local.raw_bucket}/*"]
  }
}

resource "aws_iam_role_policy" "snowflake_read" {
  name   = "cdebite-snowflake-raw-read"
  role   = aws_iam_role.snowflake.id
  policy = data.aws_iam_policy_document.snowflake_read.json
}

resource "snowflake_stage_external_s3" "raw" {
  name                = "RAW_BUCKET"
  database            = snowflake_database.cdebite.name
  schema              = snowflake_schema.raw.name
  url                 = "s3://${local.raw_bucket}/"
  storage_integration = snowflake_storage_integration_aws.raw.name

  file_format {
    parquet {}
  }

  depends_on = [aws_iam_role_policy.snowflake_read]
}
