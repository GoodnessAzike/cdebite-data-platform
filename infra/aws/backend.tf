terraform {
  backend "s3" {
    bucket       = "cdebite-tfstate-a804"
    key          = "aws/terraform.tfstate"
    region       = "eu-central-1"
    profile      = "me"
    encrypt      = true
    use_lockfile = true
  }
}