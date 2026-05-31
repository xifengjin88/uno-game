resource "aws_db_subnet_group" "convex" {
  name       = "${local.name}-db"
  subnet_ids = aws_subnet.private[*].id
  tags       = { Name = "${local.name}-db" }
}

resource "aws_db_instance" "convex" {
  identifier     = "${local.name}-convex"
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_allocated_storage * 5 # storage autoscaling ceiling
  storage_type          = "gp3"
  storage_encrypted     = true

  # Convex connects to a database whose name == instance name with "-" -> "_".
  db_name  = local.convex_database_name
  username = "convex"
  password = random_password.db.result
  port     = 5432

  db_subnet_group_name   = aws_db_subnet_group.convex.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  multi_az               = var.db_multi_az
  publicly_accessible    = false

  # The backend reaches RDS only from within the VPC (private subnet, locked SG),
  # and is configured with DO_NOT_REQUIRE_SSL=1, so we don't force TLS here.
  # Flip apply_immediately / add a custom parameter group to force_ssl if desired.
  apply_immediately       = true
  backup_retention_period = 7
  skip_final_snapshot     = true
  deletion_protection     = false

  tags = { Name = "${local.name}-convex" }
}
