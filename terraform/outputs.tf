output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.gitprofile.dns_name
}

output "ecr_repository_url" {
  description = "ECR repository URL"
  value       = aws_ecr_repository.gitprofile.repository_url
}

output "cluster_name" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.gitprofile.name
}

output "db_endpoint" {
  description = "RDS PostgreSQL endpoint"
  value       = aws_db_instance.gitprofile.endpoint
  sensitive   = true
}
