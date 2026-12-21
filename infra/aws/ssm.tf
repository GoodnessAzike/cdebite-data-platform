# The 3 secrets moved to infra/aws-secrets on 2026-12-21 (their own state drawer),
# so CI, which plans this folder, never has to read a secret.
# removed + destroy = false: forget them here, don't delete them in AWS.

removed {
  from = aws_ssm_parameter.supabase_credentials
  lifecycle {
    destroy = false
  }
}

removed {
  from = aws_ssm_parameter.google_service_account
  lifecycle {
    destroy = false
  }
}

removed {
  from = aws_ssm_parameter.cde_aws_read_keys
  lifecycle {
    destroy = false
  }
}
