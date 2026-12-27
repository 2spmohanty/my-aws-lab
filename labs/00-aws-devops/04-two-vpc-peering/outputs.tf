output "peering_connection_id" {
  description = "ID of the peering connection."
  value       = aws_vpc_peering_connection.this.id
}

output "vpc_ids" {
  description = "ID of each VPC, by name."
  value       = { for name, vpc in aws_vpc.this : name => vpc.id }
}

output "route_table_ids" {
  description = "ID of each route table, by VPC name."
  value       = { for name, table in aws_route_table.private : name => table.id }
}

output "security_group_ids" {
  description = "ID of each server's security group, by VPC name."
  value       = { for name, group in aws_security_group.server : name => group.id }
}

output "server_private_ips" {
  description = "Private address of each server, by VPC name."
  value       = { for name, server in aws_instance.server : name => server.private_ip }
}
