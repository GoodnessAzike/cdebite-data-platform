# Secrets come in through environment variables (scripts/tf_secrets.sh), never typed into code.
# ephemeral: Terraform uses them during the run and never saves them, not in state, not in plan files.

variable "supabase_credentials" {
  description = "Supabase login as one JSON: host, username, password, database_name."
  type        = string
  sensitive   = true
  ephemeral   = true
}

variable "google_service_account" {
  description = "Google service account key JSON for reading the 4 Sheets."
  type        = string
  sensitive   = true
  ephemeral   = true
}

variable "cde_aws_read_keys" {
  description = "CDE's access keys for reading their S3 bucket, as JSON."
  type        = string
  sensitive   = true
  ephemeral   = true
}

variable "snowflake_airflow_private_key" {
  description = "Private key (PEM) for Airflow's Snowflake service user AIRFLOW_SVC."
  type        = string
  sensitive   = true
  ephemeral   = true
}
