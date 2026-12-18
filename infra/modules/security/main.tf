# Security group chain, every hop by SG reference (not by CIDR):
#   internet --80--> alb --30080--> nodes --5432/9187--> db
# No 0.0.0.0/0 inbound anywhere except the ALB on 80 (and 443 for later HTTPS).
# No SSH at all: shell access only through SSM Session Manager.

variable "prefix" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "node_port" {
  type = number
}

resource "aws_security_group" "alb" {
  name        = "${var.prefix}-alb-sg"
  description = "ALB: HTTP and HTTPS from the internet"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.prefix}-alb-sg" }
}

resource "aws_security_group" "nodes" {
  name        = "${var.prefix}-nodes-sg"
  description = "k3s nodes: Traefik NodePort from the ALB, cluster traffic between nodes"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.prefix}-nodes-sg" }
}

resource "aws_security_group" "db" {
  name        = "${var.prefix}-db-sg"
  description = "PostgreSQL 5432 and postgres_exporter 9187 from the k3s nodes only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.prefix}-db-sg" }
}

# ---- ALB ----
resource "aws_vpc_security_group_ingress_rule" "alb_web" {
  for_each = { http = 80, https = 443 }

  security_group_id = aws_security_group.alb.id
  description       = "${upper(each.key)} from the internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
}

resource "aws_vpc_security_group_egress_rule" "alb_to_nodes" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Only to the Traefik NodePort on the nodes"
  referenced_security_group_id = aws_security_group.nodes.id
  ip_protocol                  = "tcp"
  from_port                    = var.node_port
  to_port                      = var.node_port
}

# ---- Nodes ----
resource "aws_vpc_security_group_ingress_rule" "nodes_from_alb" {
  security_group_id            = aws_security_group.nodes.id
  description                  = "Traefik NodePort from the ALB only"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = var.node_port
  to_port                      = var.node_port
}

resource "aws_vpc_security_group_ingress_rule" "nodes_self" {
  security_group_id            = aws_security_group.nodes.id
  description                  = "k3s between nodes: API 6443, kubelet 10250, flannel 8472/udp, metrics"
  referenced_security_group_id = aws_security_group.nodes.id
  ip_protocol                  = "-1"
}

resource "aws_vpc_security_group_egress_rule" "nodes_out" {
  security_group_id = aws_security_group.nodes.id
  description       = "Outbound through NAT: ECR, SSM, S3, CloudWatch, packages, DB"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---- Database ----
resource "aws_vpc_security_group_ingress_rule" "db_from_nodes" {
  for_each = { postgres = 5432, exporter = 9187 }

  security_group_id            = aws_security_group.db.id
  description                  = "${each.key} from the k3s nodes only"
  referenced_security_group_id = aws_security_group.nodes.id
  ip_protocol                  = "tcp"
  from_port                    = each.value
  to_port                      = each.value
}

resource "aws_vpc_security_group_egress_rule" "db_out" {
  security_group_id = aws_security_group.db.id
  description       = "Outbound through NAT: packages, SSM, S3 backups"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

output "alb_sg_id" {
  value = aws_security_group.alb.id
}

output "nodes_sg_id" {
  value = aws_security_group.nodes.id
}

output "db_sg_id" {
  value = aws_security_group.db.id
}
