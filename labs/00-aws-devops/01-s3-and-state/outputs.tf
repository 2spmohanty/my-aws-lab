output "bucket_name" {
  description = "Name of the bucket."
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "ARN to use in IAM policies that grant access to the bucket."
  value       = aws_s3_bucket.this.arn
}

output "versioning_status" {
  description = "Versioning state of the bucket."
  value       = aws_s3_bucket_versioning.this.versioning_configuration[0].status
}
