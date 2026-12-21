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