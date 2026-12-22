locals {
  # One path for every CDEBite secret, so the EC2 role needs one permission: <prefix>/*
  ssm_prefix = "/production/data-engineering/cdebite"
}

# Moved here from infra/aws on 2026-12-21, so CI (which plans infra/aws) never reads a secret.
# The import blocks adopt the 3 existing parameters into this state without recreating them.
import {
  to = aws_ssm_parameter.supabase_credentials
  id = "/production/data-engineering/cdebite/supabase/credentials"
}
import {
  to = aws_ssm_parameter.google_service_account
  id = "/production/data-engineering/cdebite/google/service-account"
}
import {
  to = aws_ssm_parameter.cde_aws_read_keys
  id = "/production/data-engineering/cdebite/cde/aws-read-keys"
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
resource "aws_ssm_parameter" "snowflake_airflow_private_key" {
  name             = "${local.ssm_prefix}/snowflake/airflow-private-key"
  description      = "Private key for Snowflake user AIRFLOW_SVC. The public key is in infra/snowflake."
  type             = "SecureString"
  value_wo         = var.snowflake_airflow_private_key
  value_wo_version = 1
}
