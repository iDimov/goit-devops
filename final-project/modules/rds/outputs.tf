output "endpoint" {
  description = "Host name for reads and writes"
  value       = var.use_aurora ? aws_rds_cluster.main[0].endpoint : aws_db_instance.main[0].address
}

output "reader_endpoint" {
  description = "Host name for reads, null without Aurora"
  value       = one(aws_rds_cluster.main[*].reader_endpoint)
}

output "port" {
  description = "Database port"
  value       = local.port
}

output "db_name" {
  description = "Name of the initial database"
  value       = var.db_name
}

output "engine_version" {
  description = "Engine and version in use"
  value       = "${local.engine} ${data.aws_rds_engine_version.main.version_actual}"
}

output "master_user_secret_arn" {
  description = "Secrets Manager secret with the master password, null when var.password is set"
  value = try(
    aws_rds_cluster.main[0].master_user_secret[0].secret_arn,
    aws_db_instance.main[0].master_user_secret[0].secret_arn,
    null,
  )
}

output "security_group_id" {
  description = "Database security group"
  value       = aws_security_group.main.id
}

output "username" {
  description = "Master user name"
  value       = var.username
}
