variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name prefix applied to all resources."
  type        = string
  default     = "uno-game"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.20.0.0/16"
}

# ---------------------------------------------------------------------------
# Cost / topology knobs
# ---------------------------------------------------------------------------

variable "enable_nat_gateway" {
  description = <<-EOT
    If true, ECS tasks run in private subnets and reach the internet (to pull
    the public Convex images from ghcr.io) through a NAT gateway (~$32/mo + data).
    If false (default, cheaper), tasks run in public subnets with a public IP for
    egress; inbound is still locked down to the ALB by security group.
  EOT
  type        = bool
  default     = false
}

variable "enable_dashboard" {
  description = "Run the Convex admin dashboard container and expose it via the ALB."
  type        = bool
  default     = true
}

variable "dashboard_admin_cidrs" {
  description = "CIDRs allowed to reach the Convex dashboard on the ALB. Lock this down to your IP."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

# ---------------------------------------------------------------------------
# Convex backend
# ---------------------------------------------------------------------------

variable "convex_backend_image" {
  description = "Convex self-hosted backend image. Pin to a release tag for production."
  type        = string
  default     = "ghcr.io/get-convex/convex-backend:latest"
}

variable "convex_dashboard_image" {
  description = "Convex self-hosted dashboard image."
  type        = string
  default     = "ghcr.io/get-convex/convex-dashboard:latest"
}

variable "backend_cpu" {
  description = "Fargate task CPU units (1024 = 1 vCPU)."
  type        = number
  default     = 1024
}

variable "backend_memory" {
  description = "Fargate task memory in MiB."
  type        = number
  default     = 2048
}

variable "backend_desired_count" {
  description = "Number of Convex backend tasks. The self-hosted backend is single-writer; keep this at 1."
  type        = number
  default     = 1
}

# ---------------------------------------------------------------------------
# RDS Postgres
# ---------------------------------------------------------------------------

variable "db_instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t4g.micro"
}

variable "db_allocated_storage" {
  description = "RDS allocated storage in GiB."
  type        = number
  default     = 20
}

variable "db_engine_version" {
  description = "Postgres engine version. Convex is tested against Postgres 17."
  type        = string
  default     = "17.4"
}

variable "db_multi_az" {
  description = "Run RDS in Multi-AZ. Roughly doubles DB cost; off by default."
  type        = bool
  default     = false
}
