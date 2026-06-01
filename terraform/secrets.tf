# Stable secret used by the Convex backend to derive admin keys. Must NOT change
# across restarts, otherwise previously generated admin keys stop working.
resource "random_id" "instance_secret" {
  byte_length = 32
}

# RDS master password. Alphanumeric only so it can be embedded in POSTGRES_URL
# without URL-encoding.
resource "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret" "db_password" {
  name        = "${local.name}/db-password"
  description = "RDS master password for Convex Postgres"

  # Allow re-creating with the same name shortly after a destroy.
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = random_password.db.result
}

resource "aws_secretsmanager_secret" "instance_secret" {
  name                    = "${local.name}/convex-instance-secret"
  description             = "Convex INSTANCE_SECRET (admin key derivation)"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "instance_secret" {
  secret_id     = aws_secretsmanager_secret.instance_secret.id
  secret_string = random_id.instance_secret.hex
}

# Full Postgres connection string WITHOUT db name / query params, the form
# Convex's POSTGRES_URL expects.
locals {
  postgres_url = "postgresql://${aws_db_instance.convex.username}:${random_password.db.result}@${aws_db_instance.convex.address}:${aws_db_instance.convex.port}"
}

resource "aws_secretsmanager_secret" "postgres_url" {
  name                    = "${local.name}/convex-postgres-url"
  description             = "POSTGRES_URL injected into the Convex backend"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "postgres_url" {
  secret_id     = aws_secretsmanager_secret.postgres_url.id
  secret_string = local.postgres_url
}
