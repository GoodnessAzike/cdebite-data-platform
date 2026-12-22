# Two roles, one job each. Both sit under SYSADMIN, so admins see what they create.
#   CDEBITE_LOADER:      creates raw tables and copies files in from the stage
#   CDEBITE_TRANSFORMER: reads raw, builds the dbt schemas

resource "snowflake_account_role" "loader" {
  provider = snowflake.securityadmin
  name     = "CDEBITE_LOADER"
}

resource "snowflake_account_role" "transformer" {
  provider = snowflake.securityadmin
  name     = "CDEBITE_TRANSFORMER"
}

resource "snowflake_grant_account_role" "to_sysadmin" {
  provider         = snowflake.securityadmin
  for_each         = { loader = snowflake_account_role.loader.name, transformer = snowflake_account_role.transformer.name }
  role_name        = each.value
  parent_role_name = "SYSADMIN"
}

locals {
  both_roles = {
    loader      = snowflake_account_role.loader.name
    transformer = snowflake_account_role.transformer.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "warehouse" {
  provider          = snowflake.securityadmin
  for_each          = local.both_roles
  account_role_name = each.value
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "WAREHOUSE"
    object_name = snowflake_warehouse.cdebite.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "database" {
  provider          = snowflake.securityadmin
  for_each          = local.both_roles
  account_role_name = each.value
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "DATABASE"
    object_name = snowflake_database.cdebite.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "raw_schema" {
  provider          = snowflake.securityadmin
  for_each          = local.both_roles
  account_role_name = each.value
  privileges        = ["USAGE"]
  on_schema {
    schema_name = snowflake_schema.raw.fully_qualified_name
  }
}

resource "snowflake_grant_privileges_to_account_role" "loader_create_tables" {
  provider          = snowflake.securityadmin
  account_role_name = snowflake_account_role.loader.name
  privileges        = ["CREATE TABLE"]
  on_schema {
    schema_name = snowflake_schema.raw.fully_qualified_name
  }
}

resource "snowflake_grant_privileges_to_account_role" "loader_stage" {
  provider          = snowflake.securityadmin
  account_role_name = snowflake_account_role.loader.name
  privileges        = ["USAGE"]
  on_schema_object {
    object_type = "STAGE"
    object_name = snowflake_stage_external_s3.raw.fully_qualified_name
  }
}

# dbt reads every raw table, including ones the loader creates later.
resource "snowflake_grant_privileges_to_account_role" "transformer_read_raw" {
  provider          = snowflake.securityadmin
  account_role_name = snowflake_account_role.transformer.name
  privileges        = ["SELECT"]
  on_schema_object {
    future {
      object_type_plural = "TABLES"
      in_schema          = snowflake_schema.raw.fully_qualified_name
    }
  }
}

resource "snowflake_grant_privileges_to_account_role" "transformer_create_schemas" {
  provider          = snowflake.securityadmin
  account_role_name = snowflake_account_role.transformer.name
  privileges        = ["CREATE SCHEMA"]
  on_account_object {
    object_type = "DATABASE"
    object_name = snowflake_database.cdebite.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "loader_file_format" {
  provider          = snowflake.securityadmin
  account_role_name = snowflake_account_role.loader.name
  privileges        = ["USAGE"]
  on_schema_object {
    object_type = "FILE FORMAT"
    object_name = snowflake_file_format_parquet.raw.fully_qualified_name
  }
}
