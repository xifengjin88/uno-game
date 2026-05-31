terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Recommended: store state remotely. Uncomment and configure once an S3
  # bucket + DynamoDB lock table exist. Left commented so `terraform init`
  # works out of the box with local state.
  #
  # backend "s3" {
  #   bucket         = "my-tfstate-bucket"
  #   key            = "uno-game/terraform.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "my-tfstate-locks"
  #   encrypt        = true
  # }
}
