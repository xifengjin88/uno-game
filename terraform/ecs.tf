data "aws_caller_identity" "current" {}

resource "aws_ecs_cluster" "main" {
  name = "${local.name}-cluster"

  setting {
    name  = "containerInsights"
    value = "disabled" # keep cost down; flip to "enabled" if you want metrics
  }
}

resource "aws_cloudwatch_log_group" "convex" {
  name              = "/ecs/${local.name}-convex"
  retention_in_days = 30
}

# ---------------------------------------------------------------------------
# IAM: execution role (pull images, write logs, read secrets at start)
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "ecs_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "execution" {
  name               = "${local.name}-ecs-execution"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

resource "aws_iam_role_policy_attachment" "execution_managed" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Allow the execution role to inject our secrets into the container at launch.
resource "aws_iam_role_policy" "execution_secrets" {
  name = "read-secrets"
  role = aws_iam_role.execution.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = ["secretsmanager:GetSecretValue"]
      Resource = [
        aws_secretsmanager_secret.postgres_url.arn,
        aws_secretsmanager_secret.instance_secret.arn,
      ]
    }]
  })
}

# ---------------------------------------------------------------------------
# IAM: task role (runtime perms — S3 storage + ECS Exec)
# ---------------------------------------------------------------------------
resource "aws_iam_role" "task" {
  name               = "${local.name}-ecs-task"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

resource "aws_iam_role_policy" "task_s3" {
  name = "convex-s3"
  role = aws_iam_role.task.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = [for b in aws_s3_bucket.convex : b.arn]
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = [for b in aws_s3_bucket.convex : "${b.arn}/*"]
      }
    ]
  })
}

# Permissions required for `aws ecs execute-command` (used to run
# generate_admin_key.sh inside the running task).
resource "aws_iam_role_policy" "task_exec" {
  name = "ecs-exec"
  role = aws_iam_role.task.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ssmmessages:CreateControlChannel",
        "ssmmessages:CreateDataChannel",
        "ssmmessages:OpenControlChannel",
        "ssmmessages:OpenDataChannel",
      ]
      Resource = "*"
    }]
  })
}

# ---------------------------------------------------------------------------
# Task definition
# ---------------------------------------------------------------------------
locals {
  backend_container = {
    name      = "convex-backend"
    image     = var.convex_backend_image
    essential = true
    portMappings = [
      { containerPort = 3210, protocol = "tcp" },
      { containerPort = 3211, protocol = "tcp" },
    ]
    environment = [
      { name = "INSTANCE_NAME", value = local.convex_instance_name },
      { name = "CONVEX_CLOUD_ORIGIN", value = local.convex_cloud_origin },
      { name = "CONVEX_SITE_ORIGIN", value = local.convex_site_origin },
      # RDS is reached only inside the VPC; skip TLS to avoid RDS CA verification.
      { name = "DO_NOT_REQUIRE_SSL", value = "1" },
      { name = "DISABLE_BEACON", value = "true" },
      { name = "RUST_LOG", value = "info" },
      # Durable storage in S3 (Fargate disk is ephemeral).
      { name = "AWS_REGION", value = var.aws_region },
      { name = "S3_STORAGE_EXPORTS_BUCKET", value = aws_s3_bucket.convex["exports"].bucket },
      { name = "S3_STORAGE_SNAPSHOT_IMPORTS_BUCKET", value = aws_s3_bucket.convex["snapshot_imports"].bucket },
      { name = "S3_STORAGE_MODULES_BUCKET", value = aws_s3_bucket.convex["modules"].bucket },
      { name = "S3_STORAGE_FILES_BUCKET", value = aws_s3_bucket.convex["files"].bucket },
      { name = "S3_STORAGE_SEARCH_BUCKET", value = aws_s3_bucket.convex["search"].bucket },
    ]
    secrets = [
      { name = "POSTGRES_URL", valueFrom = aws_secretsmanager_secret.postgres_url.arn },
      { name = "INSTANCE_SECRET", valueFrom = aws_secretsmanager_secret.instance_secret.arn },
    ]
    healthCheck = {
      command     = ["CMD-SHELL", "curl -f http://localhost:3210/version || exit 1"]
      interval    = 15
      timeout     = 5
      retries     = 5
      startPeriod = 30
    }
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.convex.name
        "awslogs-region"        = var.aws_region
        "awslogs-stream-prefix" = "backend"
      }
    }
  }

  dashboard_container = {
    name      = "convex-dashboard"
    image     = var.convex_dashboard_image
    essential = false
    portMappings = [
      { containerPort = 6791, protocol = "tcp" },
    ]
    environment = [
      { name = "NEXT_PUBLIC_DEPLOYMENT_URL", value = local.convex_cloud_origin },
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.convex.name
        "awslogs-region"        = var.aws_region
        "awslogs-stream-prefix" = "dashboard"
      }
    }
  }

  containers = var.enable_dashboard ? [local.backend_container, local.dashboard_container] : [local.backend_container]
}

resource "aws_ecs_task_definition" "convex" {
  family                   = "${local.name}-convex"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.backend_cpu
  memory                   = var.backend_memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  container_definitions = jsonencode(local.containers)
}

# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------
resource "aws_ecs_service" "convex" {
  name            = "${local.name}-convex"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.convex.arn
  desired_count   = var.backend_desired_count
  launch_type     = "FARGATE"

  enable_execute_command = true # for generate_admin_key.sh via `aws ecs execute-command`

  # Single-writer backend: never run two at once during a deploy.
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  network_configuration {
    subnets          = local.ecs_subnet_ids
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = local.ecs_assign_public_ip
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.api.arn
    container_name   = "convex-backend"
    container_port   = 3210
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.site.arn
    container_name   = "convex-backend"
    container_port   = 3211
  }

  dynamic "load_balancer" {
    for_each = var.enable_dashboard ? [1] : []
    content {
      target_group_arn = aws_lb_target_group.dashboard[0].arn
      container_name   = "convex-dashboard"
      container_port   = 6791
    }
  }

  depends_on = [
    aws_lb_listener.api,
    aws_lb_listener.site,
    aws_db_instance.convex,
  ]
}
