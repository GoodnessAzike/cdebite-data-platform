# Credentials come from the environment: AWS_PROFILE=me for local runs, the OIDC role in CI.
terraform {
  backend "s3" {
    bucket       = "cdebite-tfstate-a804"
    key          = "aws/terraform.tfstate"
    region       = "eu-central-1"
    encrypt      = true
    use_lockfile = true
  }
}