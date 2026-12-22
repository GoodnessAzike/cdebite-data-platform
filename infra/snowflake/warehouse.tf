# Compute: suspends after 60 idle seconds, so it only costs credits while a query runs.
resource "snowflake_warehouse" "cdebite" {
  name                = "CDEBITE_WH"
  warehouse_size      = "XSMALL"
  auto_suspend        = 60
  auto_resume         = true
  initially_suspended = true
}

resource "snowflake_database" "cdebite" {
  name = "CDEBITE"
}

# Raw tables: one per source table, loaded as-is from the raw bucket. dbt builds its own schemas.
resource "snowflake_schema" "raw" {
  database = snowflake_database.cdebite.name
  name     = "RAW"
}

# Named Parquet format: the loader uses it to infer each raw table's columns from its files.
# use_logical_type: read Parquet timestamps as timestamps, not raw integers.
resource "snowflake_file_format_parquet" "raw" {
  database         = snowflake_database.cdebite.name
  schema           = snowflake_schema.raw.name
  name             = "PARQUET"
  use_logical_type = "true"
}
