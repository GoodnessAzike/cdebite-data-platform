# Airflow's Snowflake login. Key pair only: the private key lives in SSM
# (/production/data-engineering/cdebite/snowflake/airflow-private-key), the public key here.

resource "snowflake_service_user" "airflow" {
  provider          = snowflake.securityadmin
  name              = "AIRFLOW_SVC"
  comment           = "Airflow: loads raw tables and runs dbt"
  default_role      = snowflake_account_role.loader.name
  default_warehouse = snowflake_warehouse.cdebite.name
  rsa_public_key    = replace(replace(file("${path.module}/airflow_svc.pub"), "/-----[A-Z ]+-----/", ""), "\n", "")
}

resource "snowflake_grant_account_role" "airflow" {
  provider  = snowflake.securityadmin
  for_each  = local.both_roles
  role_name = each.value
  user_name = snowflake_service_user.airflow.name
}
