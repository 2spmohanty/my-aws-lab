locals {
  bucket_name = "${var.name}-${var.name_suffix}"

  common_tags = {
    ManagedBy = "terraform"
    Project   = var.name
  }
}

data "aws_caller_identity" "current" {}

# -----------------------------------------------------------------------------
# Bucket
# -----------------------------------------------------------------------------

resource "aws_s3_bucket" "uploads" {
  bucket = local.bucket_name
  tags   = local.common_tags
}

# -----------------------------------------------------------------------------
# Queues
# -----------------------------------------------------------------------------

resource "aws_sqs_queue" "dead_letter" {
  count = var.enable_dead_letter_queue ? 1 : 0

  name = "${var.name}-dead-letter"
  tags = local.common_tags
}

resource "aws_sqs_queue" "this" {
  for_each = var.queues

  name                       = "${var.name}-${each.key}"
  visibility_timeout_seconds = 30
  tags                       = local.common_tags
}

# Moves a message aside after three failed attempts.
resource "aws_sqs_queue_redrive_policy" "this" {
  for_each = var.enable_dead_letter_queue ? var.queues : {}

  queue_url = aws_sqs_queue.this[each.key].url

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dead_letter[0].arn
    maxReceiveCount     = 3
  })
}

# Lets this bucket, and nothing else, send to the queues.
resource "aws_sqs_queue_policy" "from_s3" {
  for_each = aws_sqs_queue.this

  queue_url = each.value.url

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "s3.amazonaws.com" }
      Action    = "sqs:SendMessage"
      Resource  = each.value.arn
      Condition = {
        ArnEquals    = { "aws:SourceArn" = aws_s3_bucket.uploads.arn }
        StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id }
      }
    }]
  })
}

resource "aws_s3_bucket_notification" "uploads" {
  bucket = aws_s3_bucket.uploads.id

  dynamic "queue" {
    for_each = var.queues

    content {
      id            = queue.key
      queue_arn     = aws_sqs_queue.this[queue.key].arn
      events        = ["s3:ObjectCreated:*"]
      filter_prefix = queue.value.prefix
    }
  }

  # S3 checks that it may send to each queue before it accepts this. The queue
  # policy grants that, and no argument above refers to it.
  depends_on = [aws_sqs_queue_policy.from_s3]
}

# -----------------------------------------------------------------------------
# Function identity
# -----------------------------------------------------------------------------

resource "aws_iam_role" "function" {
  name = "${var.name}-function"
  tags = local.common_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "function" {
  name = "read-queues-and-write-logs"
  role = aws_iam_role.function.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"]
        Resource = [for queue in aws_sqs_queue.this : queue.arn]
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.function.arn}:*"
      },
    ]
  })
}

# -----------------------------------------------------------------------------
# Function
# -----------------------------------------------------------------------------

data "archive_file" "function" {
  type        = "zip"
  source_file = "${path.module}/src/handler.py"
  output_path = "${path.module}/build/function.zip"
}

resource "aws_cloudwatch_log_group" "function" {
  name              = "/aws/lambda/${var.name}"
  retention_in_days = 7
  tags              = local.common_tags
}

resource "aws_lambda_function" "this" {
  function_name    = var.name
  role             = aws_iam_role.function.arn
  runtime          = "python3.13"
  handler          = "handler.handler"
  filename         = data.archive_file.function.output_path
  source_code_hash = data.archive_file.function.output_base64sha256
  timeout          = 5
  tags             = local.common_tags

  # Otherwise Lambda could create the log group first, without a retention limit.
  depends_on = [aws_cloudwatch_log_group.function]
}

resource "aws_lambda_event_source_mapping" "this" {
  for_each = aws_sqs_queue.this

  event_source_arn = each.value.arn
  function_name    = aws_lambda_function.this.arn

  # One message at a time, so a bad file never holds back a good one.
  batch_size = 1

  # Lambda checks that the role can read the queue before it accepts this.
  depends_on = [aws_iam_role_policy.function]
}
