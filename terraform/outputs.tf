output "frontend_url" {
  description = "Public URL of the deployed web app."
  value       = "https://${aws_cloudfront_distribution.frontend.domain_name}"
}

output "frontend_bucket" {
  description = "S3 bucket the built frontend (dist/) is uploaded to."
  value       = aws_s3_bucket.frontend.bucket
}

output "frontend_cloudfront_id" {
  description = "CloudFront distribution ID for the frontend (used for cache invalidation)."
  value       = aws_cloudfront_distribution.frontend.id
}

output "convex_cloud_url" {
  description = "Public Convex cloud/API origin. Set as VITE_CONVEX_URL and CONVEX_SELF_HOSTED_URL."
  value       = local.convex_cloud_origin
}

output "convex_site_url" {
  description = "Public Convex site/HTTP-actions origin. Set as VITE_CONVEX_SITE_URL."
  value       = local.convex_site_origin
}

output "dashboard_url" {
  description = "Convex admin dashboard URL (lock down dashboard_admin_cidrs)."
  value       = var.enable_dashboard ? "http://${aws_lb.main.dns_name}:6791" : "disabled"
}

output "ecs_cluster" {
  description = "ECS cluster name (for `aws ecs execute-command`)."
  value       = aws_ecs_cluster.main.name
}

output "ecs_service" {
  description = "ECS service name."
  value       = aws_ecs_service.convex.name
}

output "rds_endpoint" {
  description = "RDS Postgres endpoint (private)."
  value       = aws_db_instance.convex.address
}
