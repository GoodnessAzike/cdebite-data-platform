terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.7"
    }
  }
}

provider "aws" {
  # No profile here, so the same code runs locally (AWS_PROFILE=me) and in CI (OIDC role).
  region = "eu-central-1"

  default_tags {
    tags = {
      project     = "cdebite"
      team        = "data-engineering"
      environment = "production"
      managed_by  = "terraform"
    }
  }
}