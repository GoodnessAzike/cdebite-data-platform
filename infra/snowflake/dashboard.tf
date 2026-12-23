# The dashboard: Streamlit in Snowflake, deployed from this repository's main branch.
# Snowflake reads the public repository directly, so no key or upload is needed anywhere.
# The app is created by, and runs as, CDEBITE_DASHBOARD, which can only read the marts.

locals {
  github_owner = "https://github.com/GoodnessAzike/"
  app_sha = sha1(join("", [
    for f in ["app.py", "environment.yml"] : filesha1("${path.module}/../../dashboard/${f}")
  ]))
}

resource "snowflake_schema" "apps" {
  database = snowflake_database.cdebite.name
  name     = "APPS"
}

# The provider's API integration resource has no Git type yet, so it is created in SQL.
resource "snowflake_execute" "github" {
  execute = "CREATE API INTEGRATION CDEBITE_GITHUB API_PROVIDER = git_https_api API_ALLOWED_PREFIXES = ('${local.github_owner}') ENABLED = TRUE"
  revert  = "DROP API INTEGRATION CDEBITE_GITHUB"
}

resource "snowflake_git_repository" "cdebite" {
  database        = snowflake_database.cdebite.name
  schema          = snowflake_schema.apps.name
  name            = "CDEBITE_REPO"
  origin          = "${local.github_owner}cdebite-data-platform"
  api_integration = "CDEBITE_GITHUB"
  depends_on      = [snowflake_execute.github]
}

resource "snowflake_account_role" "dashboard" {
  provider = snowflake.securityadmin
  name     = "CDEBITE_DASHBOARD"
}

resource "snowflake_grant_account_role" "dashboard_to_sysadmin" {
  provider         = snowflake.securityadmin
  role_name        = snowflake_account_role.dashboard.name
  parent_role_name = "SYSADMIN"
}

resource "snowflake_grant_privileges_to_account_role" "dashboard_objects" {
  provider = snowflake.securityadmin
  for_each = {
    WAREHOUSE = snowflake_warehouse.cdebite.name
    DATABASE  = snowflake_database.cdebite.name
  }
  account_role_name = snowflake_account_role.dashboard.name
  privileges        = ["USAGE"]
  on_account_object {
    object_type = each.key
    object_name = each.value
  }
}

# Terraform logs in as this role to deploy the app.
resource "snowflake_grant_account_role" "dashboard_to_terraform" {
  provider  = snowflake.securityadmin
  role_name = snowflake_account_role.dashboard.name
  user_name = "TERRAFORM_SVC"
}

resource "snowflake_grant_privileges_to_account_role" "dashboard_apps_schema" {
  provider          = snowflake.securityadmin
  account_role_name = snowflake_account_role.dashboard.name
  privileges        = ["USAGE", "CREATE STREAMLIT"]
  on_schema {
    schema_name = snowflake_schema.apps.fully_qualified_name
  }
}

# Fetch main and read the app's files from it.
resource "snowflake_grant_privileges_to_account_role" "dashboard_repo" {
  provider          = snowflake.securityadmin
  account_role_name = snowflake_account_role.dashboard.name
  privileges        = ["READ", "WRITE"]
  on_schema_object {
    object_type = "GIT REPOSITORY"
    object_name = snowflake_git_repository.cdebite.fully_qualified_name
  }
}

# Snowflake copies the app's files once, at create. A change to a dashboard file changes
# this statement, so the next apply fetches main and recreates the app from it.
resource "snowflake_execute" "dashboard" {
  provider = snowflake.dashboard
  execute  = <<-SQL
    EXECUTE IMMEDIATE $$
    BEGIN
      -- dashboard files ${local.app_sha}
      ALTER GIT REPOSITORY ${snowflake_git_repository.cdebite.fully_qualified_name} FETCH;
      CREATE OR REPLACE STREAMLIT CDEBITE.APPS.CDEBITE_DASHBOARD
        FROM '@${snowflake_git_repository.cdebite.fully_qualified_name}/branches/main/dashboard/'
        MAIN_FILE = 'app.py'
        RUNTIME_NAME = 'SYSTEM$WAREHOUSE_RUNTIME'
        QUERY_WAREHOUSE = ${snowflake_warehouse.cdebite.name}
        TITLE = 'CDEBite';
      ALTER STREAMLIT CDEBITE.APPS.CDEBITE_DASHBOARD ADD LIVE VERSION FROM LAST;
    END;
    $$
  SQL
  revert   = "DROP STREAMLIT IF EXISTS CDEBITE.APPS.CDEBITE_DASHBOARD"

  depends_on = [
    snowflake_grant_account_role.dashboard_to_sysadmin,
    snowflake_grant_privileges_to_account_role.dashboard_objects,
    snowflake_grant_privileges_to_account_role.dashboard_apps_schema,
    snowflake_grant_privileges_to_account_role.dashboard_repo,
    snowflake_grant_account_role.dashboard_to_terraform,
  ]
}
