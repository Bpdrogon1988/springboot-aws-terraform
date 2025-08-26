output "alb_dns_name" { value = aws_lb.app.dns_name }
output "ecr_repo_url" { value = aws_ecr_repository.api.repository_url }
output "rds_endpoint" { value = aws_db_instance.postgres.address }
