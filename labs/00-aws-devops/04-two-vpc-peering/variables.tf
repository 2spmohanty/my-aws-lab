variable "aws_region" {
  description = "AWS Region that holds both networks."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for the Name tag of every resource."
  type        = string
  default     = "tf-basics-peering"
}

variable "vpcs" {
  description = "The two VPCs to connect, keyed by name."
  type = map(object({
    cidr_block = string
  }))

  validation {
    condition     = toset(keys(var.vpcs)) == toset(["alpha", "beta"])
    error_message = "vpcs must have exactly two keys: alpha and beta."
  }

  validation {
    condition     = length(distinct([for vpc in values(var.vpcs) : vpc.cidr_block])) == length(var.vpcs)
    error_message = "Each VPC needs its own IPv4 range, because peered VPCs must not overlap."
  }
}

variable "service_port" {
  description = "TCP port that each server opens to the other VPC."
  type        = number
  default     = 8080
}
