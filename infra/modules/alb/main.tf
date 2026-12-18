# Internet-facing Application Load Balancer in both public subnets.
#   :80 -> target group = Traefik NodePort on both k3s nodes (private subnets)
# Health check /readyz through the ingress: a node is healthy only when
# Traefik, an app pod and its database and storage all answer.
# HTTPS is not enabled (no domain in the lab, ADR 0002); the SG already allows 443.

variable "prefix" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "security_group_id" {
  type = string
}

variable "node_port" {
  type = number
}

resource "aws_lb" "this" {
  name                       = substr("${var.prefix}-alb", 0, 32)
  load_balancer_type         = "application"
  internal                   = false
  subnets                    = var.public_subnet_ids
  security_groups            = [var.security_group_id]
  drop_invalid_header_fields = true
  idle_timeout               = 60
  tags                       = { Name = "${var.prefix}-alb" }
}

resource "aws_lb_target_group" "nodes" {
  name                 = substr("${var.prefix}-tg", 0, 32)
  port                 = var.node_port
  protocol             = "HTTP"
  vpc_id               = var.vpc_id
  target_type          = "instance"
  deregistration_delay = 30

  health_check {
    path                = "/readyz"
    port                = "traffic-port"
    matcher             = "200"
    interval            = 10
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = { Name = "${var.prefix}-tg" }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.nodes.arn
  }
}

output "dns_name" {
  value = aws_lb.this.dns_name
}

output "target_group_arn" {
  value = aws_lb_target_group.nodes.arn
}

output "arn_suffix" {
  value = aws_lb.this.arn_suffix
}
