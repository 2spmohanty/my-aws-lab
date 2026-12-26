variable "aws_region" {
  description = "AWS Region that holds the bucket."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment. Becomes part of the bucket name and its tags."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "environment must be dev, test or prod."
  }
}

variable "name_suffix" {
  description = "Makes the bucket name unique, because S3 bucket names are shared by all AWS customers."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{4,12}$", var.name_suffix))
    error_message = "name_suffix must be 4 to 12 lowercase letters or digits."
  }
}

variable "owner" {
  description = "Team that answers for the bucket."
  type        = string
  default     = "platform"
}

variable "noncurrent_retention_days" {
  description = "Days to keep an object version after a newer one replaces it."
  type        = number
  default     = 30

  validation {
    condition     = var.noncurrent_retention_days >= 1
    error_message = "noncurrent_retention_days must be at least 1."
  }
}