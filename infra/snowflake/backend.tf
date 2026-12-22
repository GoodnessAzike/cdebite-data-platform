terraform {
  backend "s3" {
    bucket       = "cdebite-tfstate-a804"
    key          = "snowflake/terraform.tfstate" # its own state file: CI never needs Snowflake's key
    region       = "eu-central-1"
    profile      = "me"
    encrypt      = true
    use_lockfile = true
  }
}
