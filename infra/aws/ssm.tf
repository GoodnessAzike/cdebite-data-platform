locals {
  # One path for every CDEBite secret, so the EC2 badge needs one door: <prefix>/*
  ssm_prefix = "/production/data-engineering/cdebite"
}

# Write-only (value_wo): sent to AWS, never saved in code or state.
# To change a secret: update the private file, bump its value_wo_version, apply.

resource "aws_ssm_parameter" "supabase_credentials" {
  name             = "${local.ssm_prefix}/supabase/credentials"
  description      = "Supabase login as one JSON. The parts change together."
  type             = "SecureString"
  value_wo         = var.supabase_credentials
  value_wo_version = 1
}

resource "aws_ssm_parameter" "google_service_account" {
  name             = "${local.ssm_prefix}/google/service-account"
  description      = "Google service account key for the 4 Sheets."
  type             = "SecureString"
  value_wo         = var.google_service_account
  value_wo_version = 1
}

resource "aws_ssm_parameter" "cde_aws_read_keys" {
  name             = "${local.ssm_prefix}/cde/aws-read-keys"
  description      = "CDE's access keys, read only, for their S3 bucket."
  type             = "SecureString"
  value_wo         = var.cde_aws_read_keys
  value_wo_version = 1
}