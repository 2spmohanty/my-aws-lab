locals {
  # Which VPC sits at the other end, seen from each one.
  peer_of = {
    alpha = "beta"
    beta  = "alpha"
  }

  common_tags = {
    ManagedBy = "terraform"
    Project   = var.name
  }
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# -----------------------------------------------------------------------------
# Two networks
# -----------------------------------------------------------------------------

resource "aws_vpc" "this" {
  for_each = var.vpcs

  cidr_block = each.value.cidr_block
  tags       = merge(local.common_tags, { Name = "${var.name}-${each.key}" })
}

resource "aws_subnet" "private" {
  for_each = aws_vpc.this

  vpc_id     = each.value.id
  cidr_block = cidrsubnet(each.value.cidr_block, 8, 1)
  tags       = merge(local.common_tags, { Name = "${var.name}-${each.key}" })
}

resource "aws_route_table" "private" {
  for_each = aws_vpc.this

  vpc_id = each.value.id
  tags   = merge(local.common_tags, { Name = "${var.name}-${each.key}" })
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[each.key].id
}

# -----------------------------------------------------------------------------
# The connection, and a route to it from each side
# -----------------------------------------------------------------------------

resource "aws_vpc_peering_connection" "this" {
  vpc_id      = aws_vpc.this["alpha"].id
  peer_vpc_id = aws_vpc.this["beta"].id
  auto_accept = true
  tags        = merge(local.common_tags, { Name = var.name })
}

resource "aws_route" "to_peer" {
  for_each = local.peer_of

  route_table_id            = aws_route_table.private[each.key].id
  destination_cidr_block    = aws_vpc.this[each.value].cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.this.id
}

# -----------------------------------------------------------------------------
# Firewalls that trust each other
# -----------------------------------------------------------------------------

resource "aws_security_group" "server" {
  for_each = aws_vpc.this

  name        = "${var.name}-${each.key}"
  description = "Server in VPC ${each.key}"
  vpc_id      = each.value.id
  tags        = merge(local.common_tags, { Name = "${var.name}-${each.key}" })
}

resource "aws_vpc_security_group_ingress_rule" "from_peer" {
  for_each = local.peer_of

  security_group_id            = aws_security_group.server[each.key].id
  referenced_security_group_id = aws_security_group.server[each.value].id
  description                  = "Service port from the server in ${each.value}"
  ip_protocol                  = "tcp"
  from_port                    = var.service_port
  to_port                      = var.service_port

  # A group in another VPC can be named only while the peering is active, and
  # no argument above refers to the peering.
  depends_on = [aws_vpc_peering_connection.this]
}

resource "aws_vpc_security_group_egress_rule" "to_peer" {
  for_each = local.peer_of

  security_group_id = aws_security_group.server[each.key].id
  cidr_ipv4         = aws_vpc.this[each.value].cidr_block
  description       = "Service port to VPC ${each.value}"
  ip_protocol       = "tcp"
  from_port         = var.service_port
  to_port           = var.service_port
}

# -----------------------------------------------------------------------------
# One server in each VPC
# -----------------------------------------------------------------------------

resource "aws_instance" "server" {
  for_each = aws_subnet.private

  ami                    = data.aws_ami.al2023.id
  instance_type          = "t3.micro"
  subnet_id              = each.value.id
  vpc_security_group_ids = [aws_security_group.server[each.key].id]

  # Python is part of the image, so the server needs no internet access.
  user_data = <<-EOT
    #!/bin/bash
    systemd-run --unit=web python3 -m http.server ${var.service_port}
  EOT

  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required"
  }

  tags = merge(local.common_tags, { Name = "${var.name}-${each.key}" })
}

#########


