output "s3_bucket_url" {
  description = "URL of the state bucket"
  value       = "https://${aws_s3_bucket.state.bucket_regional_domain_name}"
}

output "dynamodb_table_name" {
  description = "Name of the state lock table"
  value       = aws_dynamodb_table.locks.name
}
