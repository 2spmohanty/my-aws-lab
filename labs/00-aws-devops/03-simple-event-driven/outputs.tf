output "bucket_name" {
  description = "Bucket to upload files to."
  value       = aws_s3_bucket.uploads.id
}

output "queue_urls" {
  description = "URL of each queue, by name."
  value       = { for name, queue in aws_sqs_queue.this : name => queue.url }
}

output "dead_letter_queue_url" {
  description = "URL of the dead-letter queue, or null when it is switched off."
  value       = one(aws_sqs_queue.dead_letter[*].url)
}

output "function_name" {
  description = "Name of the Lambda function."
  value       = aws_lambda_function.this.function_name
}

output "log_group_name" {
  description = "Log group that holds the function's output."
  value       = aws_cloudwatch_log_group.function.name
}
