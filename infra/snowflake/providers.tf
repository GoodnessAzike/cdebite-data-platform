# The Snowflake stack: applied locally only, with Terraform's own Snowflake service user.
# Snowflake runs in AWS eu-west-2 (London); the raw bucket is in eu-central-1. Cross-region
# transfer is about $0.02/GB, negligible at this size.

terraform {
  required_version = ">= 1.10"

  required_providers {
    snowflake = {
      source  = "snowflakedb/snowflake"
      version = "~> 2.25"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

locals {
  snowflake_login = {
    organization_name = "EPGXFRF"
    account_name      = "OL23251"
    user              = "TERRAFORM_SVC"
    private_key       = file(pathexpand("~/.snowflake/terraform_key.p8"))
  }
}

# Warehouses, databases, schemas, the storage integration and the stage.
provider "snowflake" {
  organization_name = local.snowflake_login.organization_name
  account_name      = local.snowflake_login.account_name
  user              = local.snowflake_login.user
  authenticator     = "SNOWFLAKE_JWT"
  private_key       = local.snowflake_login.private_key
  role              = "SYSADMIN"
}

# Roles, users and grants.
provider "snowflake" {
  alias             = "securityadmin"
  organization_name = local.snowflake_login.organization_name
  account_name      = local.snowflake_login.account_name
  user              = local.snowflake_login.user
  authenticator     = "SNOWFLAKE_JWT"
  private_key       = local.snowflake_login.private_key
  role              = "SECURITYADMIN"
}

# The dashboard. A Streamlit app runs as the role that owns it, and ownership can't be
# transferred, so the app is created under the role it runs as.
provider "snowflake" {
  alias             = "dashboard"
  organization_name = local.snowflake_login.organization_name
  account_name      = local.snowflake_login.account_name
  user              = local.snowflake_login.user
  authenticator     = "SNOWFLAKE_JWT"
  private_key       = local.snowflake_login.private_key
  role              = "CDEBITE_DASHBOARD"
  warehouse         = "CDEBITE_WH" # the deploy runs a Snowflake script, which needs one
}

provider "aws" {
  region  = "eu-central-1"
  profile = "me"

  default_tags {
    tags = {
      project     = "cdebite"
      team        = "data-engineering"
      environment = "production"
      managed_by  = "terraform"
    }
  }
}
