# The secrets stack: applied from my laptop only. CI never plans it, so CI never reads a secret.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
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