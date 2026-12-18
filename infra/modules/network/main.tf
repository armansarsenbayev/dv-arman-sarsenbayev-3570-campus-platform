# Network carved from the variant CIDR 10.221.0.0/16:
#   public-a 10.221.0.0/24   public-b 10.221.1.0/24    ALB (needs 2 zones) + NAT gateway
#   app-a    10.221.10.0/24  app-b    10.221.11.0/24   k3s server / agent (private)
#   db-a     10.221.20.0/24                            PostgreSQL VM (private)
# Nothing gets a public IP: only the ALB and the NAT gateway face the internet.

variable "prefix" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "azs" {
  type = list(string)
}

locals {
  subnets = {
    "public-a" = { tier = "public", az = var.azs[0], netnum = 0 }
    "public-b" = { tier = "public", az = var.azs[1], netnum = 1 }
    "app-a"    = { tier = "app", az = var.azs[0], netnum = 10 }
    "app-b"    = { tier = "app", az = var.azs[1], netnum = 11 }
    "db-a"     = { tier = "db", az = var.azs[0], netnum = 20 }
  }
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "${var.prefix}-vpc" }
}

# The default security group of the VPC gets no rules at all.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.prefix}-default-locked" }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.prefix}-igw" }
}

resource "aws_subnet" "this" {
  for_each = local.subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, each.value.netnum)
  availability_zone       = each.value.az
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.prefix}-${each.key}"
    Tier = each.value.tier
  }
}

# One NAT gateway for the private subnets: apt, k3s install, ECR, SSM, CloudWatch.
# One zone only to save budget (ADR 0002); it is destroyed every evening.
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${var.prefix}-nat-eip" }
}

resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.this["public-a"].id
  tags          = { Name = "${var.prefix}-nat" }
  depends_on    = [aws_internet_gateway.this]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }
  tags = { Name = "${var.prefix}-rt-public" }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this.id
  }
  tags = { Name = "${var.prefix}-rt-private" }
}

resource "aws_route_table_association" "this" {
  for_each = local.subnets

  subnet_id      = aws_subnet.this[each.key].id
  route_table_id = each.value.tier == "public" ? aws_route_table.public.id : aws_route_table.private.id
}

# Free gateway endpoint: S3 traffic (backups, ECR layers) skips the NAT gateway.
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]
  tags              = { Name = "${var.prefix}-s3-endpoint" }
}

data "aws_region" "current" {}

# Second layer on the DB subnet (the security group is the first):
# PostgreSQL 5432 and the exporter 9187 only from the app subnets.
resource "aws_network_acl" "db" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = [aws_subnet.this["db-a"].id]
  tags       = { Name = "${var.prefix}-nacl-db" }
}

locals {
  app_cidrs = [for k in ["app-a", "app-b"] : aws_subnet.this[k].cidr_block]
  db_in_rules = merge(
    { for i, c in local.app_cidrs : tostring(100 + i * 10) => { cidr = c, port = 5432 } },
    { for i, c in local.app_cidrs : tostring(120 + i * 10) => { cidr = c, port = 9187 } },
  )
}

resource "aws_network_acl_rule" "db_in_app" {
  for_each = local.db_in_rules

  network_acl_id = aws_network_acl.db.id
  rule_number    = tonumber(each.key)
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = each.value.port
  to_port        = each.value.port
}

# 190: PostgreSQL from anywhere else is denied before the ephemeral range below
resource "aws_network_acl_rule" "db_in_deny_pg" {
  network_acl_id = aws_network_acl.db.id
  rule_number    = 190
  egress         = false
  protocol       = "tcp"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 5432
  to_port        = 5432
}

# 200: replies to connections the DB VM opened (apt, SSM, S3 via NAT/endpoint)
resource "aws_network_acl_rule" "db_in_ephemeral" {
  network_acl_id = aws_network_acl.db.id
  rule_number    = 200
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# Outbound: HTTPS and HTTP (packages, SSM, S3) and replies inside the VPC
resource "aws_network_acl_rule" "db_out_web" {
  for_each = { "100" = 443, "110" = 80 }

  network_acl_id = aws_network_acl.db.id
  rule_number    = tonumber(each.key)
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = each.value
  to_port        = each.value
}

resource "aws_network_acl_rule" "db_out_replies" {
  network_acl_id = aws_network_acl.db.id
  rule_number    = 200
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.vpc_cidr
  from_port      = 1024
  to_port        = 65535
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "subnets" {
  value = {
    for name, s in aws_subnet.this :
    name => { id = s.id, cidr = s.cidr_block, az = s.availability_zone, tier = local.subnets[name].tier }
  }
}

output "public_subnet_ids" {
  value = [for k in ["public-a", "public-b"] : aws_subnet.this[k].id]
}

output "nat_public_ip" {
  value = aws_eip.nat.public_ip
}
