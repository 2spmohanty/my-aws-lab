variable "aws_region" {
  description = "AWS Region that holds the network."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for the Name tag of every resource."
  type        = string
  default     = "tf-basics-web"
}

variable "vpc_cidr" {
  description = "IPv4 range of the VPC. The public subnet takes the first /24 inside it."
  type        = string
  default     = "10.20.0.0/16"

  validation {
    condition     = can(cidrsubnet(var.vpc_cidr, 8, 0))
    error_message = "vpc_cidr must be a valid IPv4 range such as 10.20.0.0/16."
  }
}

variable "instance_type" {
  description = "Size of the web server. Must be an x86_64 type, to match the AMI."
  type        = string
  default     = "t3.micro"
}

variable "page_text" {
  description = "Text that the web server returns."
  type        = string
  default     = "Hello from Terraform"
}

variable "ingress_rules" {
  description = "Inbound TCP ports to open, keyed by a short name."
  type = map(object({
    port        = number
    cidr_blocks = list(string)
  }))

  validation {
    condition = alltrue([
      for rule in values(var.ingress_rules) :
      !(rule.port == 22 && contains(rule.cidr_blocks, "0.0.0.0/0"))
    ])
    error_message = "Port 22 must not be open to 0.0.0.0/0."
  }
}
