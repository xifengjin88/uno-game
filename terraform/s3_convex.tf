# Durable storage for the Convex backend. On Fargate the container filesystem is
# ephemeral, so file/module/export/search data MUST live in S3 (document data
# itself lives in Postgres). These map to the S3_STORAGE_*_BUCKET env vars.

locals {
  convex_buckets = {
    exports         = "exports"
    snapshot_imports = "snapshot-imports"
    modules         = "modules"
    files           = "files"
    search          = "search"
  }
}

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "convex" {
  for_each = local.convex_buckets
  bucket   = "${local.name}-convex-${each.value}-${random_id.bucket_suffix.hex}"
  tags     = { Name = "${local.name}-convex-${each.value}" }
}

resource "aws_s3_bucket_public_access_block" "convex" {
  for_each                = aws_s3_bucket.convex
  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "convex" {
  for_each = aws_s3_bucket.convex
  bucket   = each.value.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "convex" {
  for_each = aws_s3_bucket.convex
  bucket   = each.value.id
  versioning_configuration {
    status = "Enabled"
  }
}
