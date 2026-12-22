# Loads CDEBite secrets from my private files into TF_VAR_ variables for Terraform.
  # Use:  source scripts/tf_secrets.sh   (nothing is printed, nothing is typed)

  # infra/aws has no profile in code (so CI can run it): local runs use this profile.
  export AWS_PROFILE=me

  export TF_VAR_supabase_credentials="$(cat ~/.cde_supabase)"
  export TF_VAR_google_service_account="$(cat ~/.cde_gsheets.json)"

  cde_id="$(aws configure get aws_access_key_id --profile cde)"
  cde_secret="$(aws configure get aws_secret_access_key --profile cde)"
  export TF_VAR_cde_aws_read_keys="{\"aws_access_key_id\":\"$cde_id\",\"aws_secret_access_key\":\"$cde_secret\"}"
  unset cde_id cde_secret

  export TF_VAR_snowflake_airflow_private_key="$(cat ~/.snowflake/airflow_key.p8)"

  export TF_VAR_alert_email="$(cat ~/.cde_alert_email)"
  echo "CDEBite secrets loaded for Terraform (values hidden)"