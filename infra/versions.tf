terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Local state by default: nothing is shared, nothing is locked, and no
  # bucket has to exist before the first run. Move to the S3 backend in
  # docs/deploy.md before a second person applies this.
  backend "local" {}
}
