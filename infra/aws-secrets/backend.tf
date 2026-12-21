terraform {
  backend "s3" {
    bucket       = "cdebite-tfstate-a804"
    key          = "aws-secrets/terraform.tfstate" # its own state file, apart from the main stack
    region       = "eu-central-1"
    profile      = "me"
    encrypt      = true
    use_lockfile = true
  }
}
