output "s3_bucket_url" {
  description = "URL of the state bucket"
  value       = module.s3_backend.s3_bucket_url
}

output "dynamodb_table_name" {
  description = "Name of the state lock table"
  value       = module.s3_backend.dynamodb_table_name
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "nat_gateway_public_ip" {
  description = "Outbound IP address of the private subnets"
  value       = module.vpc.nat_gateway_public_ip
}

output "ecr_repository_url" {
  description = "ECR repository URL"
  value       = module.ecr.repository_url
}

output "eks_cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Kubernetes API endpoint"
  value       = module.eks.cluster_endpoint
}

output "jenkins_port_forward" {
  description = "Opens Jenkins at http://localhost:8080"
  value       = module.jenkins.port_forward
}

output "jenkins_admin_password" {
  description = "Password of the Jenkins admin user"
  value       = module.jenkins.admin_password
  sensitive   = true
}

output "argo_cd_port_forward" {
  description = "Opens Argo CD at https://localhost:8081"
  value       = module.argo_cd.port_forward
}

output "argo_cd_admin_password" {
  description = "Initial password of the Argo CD admin user"
  value       = module.argo_cd.admin_password
  sensitive   = true
}

output "db_endpoint" {
  description = "Database host name"
  value       = module.rds.endpoint
}

output "db_engine_version" {
  description = "Database engine and version"
  value       = module.rds.engine_version
}

output "grafana_port_forward" {
  description = "Opens Grafana at http://localhost:3000"
  value       = module.monitoring.port_forward
}

output "grafana_admin_password" {
  description = "Password of the Grafana admin user"
  value       = module.monitoring.admin_password
  sensitive   = true
}
