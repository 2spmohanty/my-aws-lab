variable "aws_region" {
  description = "AWS Region that holds the pipeline."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for every resource name."
  type        = string
  default     = "tf-basics-events"
}

variable "name_suffix" {
  description = "Makes the bucket name unique, because S3 bucket names are shared by all AWS customers."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{4,12}$", var.name_suffix))
    error_message = "name_suffix must be 4 to 12 lowercase letters or digits."
  }
}

variable "queues" {
  description = "One queue per entry. Each receives uploads whose key starts with its prefix."
  type = map(object({
    prefix = string
  }))
}

variable "enable_dead_letter_queue" {
  description = "Move a message to a separate queue after three failed attempts."
  type        = bool
  default     = true
}
