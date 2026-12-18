terraform {
  # 1.10+ for S3 native state locking (use_lockfile)
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state, bucket made once by infra/bootstrap. Private, encrypted, versioned.
  # The lock file stops two applies at once. Backend blocks cannot use variables.
  backend "s3" {
    bucket       = "dv-arman-sarsenbayev-3570-tfstate"
    key          = "platform/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.prefix
      Owner     = replace(var.owner, "/[()]/", "") # SSM rejects tag values with brackets
      Theme     = var.theme
      Course    = "CSS4003"
      ManagedBy = "terraform"
    }
  }
}
