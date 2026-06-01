resource "aws_security_group" "alb" {
  name        = "${local.name}-alb"
  description = "ALB ingress"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.name}-alb" }
}

# CloudFront -> ALB on the public Convex listeners (api :80, site :8080).
# These are only reached through CloudFront, but the ALB is internet-facing,
# so we accept from anywhere on those ports and rely on CloudFront in front.
resource "aws_security_group_rule" "alb_api" {
  type              = "ingress"
  security_group_id = aws_security_group.alb.id
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  description       = "Convex cloud/API origin (via CloudFront)"
}

resource "aws_security_group_rule" "alb_site" {
  type              = "ingress"
  security_group_id = aws_security_group.alb.id
  from_port         = 8080
  to_port           = 8080
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  description       = "Convex site/HTTP-actions origin (via CloudFront)"
}

resource "aws_security_group_rule" "alb_dashboard" {
  count             = var.enable_dashboard ? 1 : 0
  type              = "ingress"
  security_group_id = aws_security_group.alb.id
  from_port         = 6791
  to_port           = 6791
  protocol          = "tcp"
  cidr_blocks       = var.dashboard_admin_cidrs
  description       = "Convex dashboard (admin)"
}

# --- ECS tasks ---
resource "aws_security_group" "ecs" {
  name        = "${local.name}-ecs"
  description = "Convex backend tasks"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "Backend API from ALB"
    from_port       = 3210
    to_port         = 3210
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  ingress {
    description     = "Backend site/HTTP actions from ALB"
    from_port       = 3211
    to_port         = 3211
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  dynamic "ingress" {
    for_each = var.enable_dashboard ? [1] : []
    content {
      description     = "Dashboard from ALB"
      from_port       = 6791
      to_port         = 6791
      protocol        = "tcp"
      security_groups = [aws_security_group.alb.id]
    }
  }

  egress {
    description = "All outbound (DB, S3, image pulls)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.name}-ecs" }
}

# --- RDS ---
resource "aws_security_group" "rds" {
  name        = "${local.name}-rds"
  description = "Postgres, reachable only from ECS tasks"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "Postgres from ECS"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs.id]
  }

  tags = { Name = "${local.name}-rds" }
}
