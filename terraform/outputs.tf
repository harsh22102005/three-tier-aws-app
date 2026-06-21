output "frontend_alb_dns" {
  description = "Public URL to access the app"
  value       = aws_lb.frontend_alb.dns_name
}

output "backend_alb_dns" {
  description = "Internal backend ALB DNS (not public)"
  value       = aws_lb.backend_alb.dns_name
}

output "rds_endpoint" {
  description = "MySQL RDS endpoint"
  value       = aws_db_instance.mysql.address
}

output "vpc_id" {
  value = aws_vpc.main.id
}
