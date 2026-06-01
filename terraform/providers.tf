provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "terraform"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name = var.project_name

  # Convex derives its Postgres database name from the instance name,
  # replacing "-" with "_". Keep these two in sync.
  convex_instance_name = "convex-self-hosted"
  convex_database_name = "convex_self_hosted"

  # Two AZs is enough for RDS (needs >=2 for the subnet group) and keeps cost low.
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
}
