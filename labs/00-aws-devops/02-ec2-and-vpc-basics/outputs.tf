output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "subnet_id" {
  description = "ID of the public subnet."
  value       = aws_subnet.public.id
}

output "security_group_id" {
  description = "ID of the web server's security group."
  value       = aws_security_group.web.id
}

output "instance_id" {
  description = "ID of the web server."
  value       = aws_instance.web.id
}

output "ami_name" {
  description = "Name of the image that the lookup found."
  value       = data.aws_ami.al2023.name
}

output "url" {
  description = "Address of the web page."
  value       = "http://${aws_instance.web.public_ip}"
}
