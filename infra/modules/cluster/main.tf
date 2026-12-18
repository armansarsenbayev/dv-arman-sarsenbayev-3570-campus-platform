# k3s-2-nodes (variant cluster managed-k8s-if-credits: no EKS budget in Learner Lab, ADR 0001):
#   server  t3.medium  app-a 10.221.10.10  control plane + workloads (also Prometheus, Grafana)
#   agent   t3.small   app-b                workloads; drained in the node failure drill
# Both in private subnets, both targets of the ALB on the Traefik NodePort.

variable "prefix" {
  type = string
}

variable "region" {
  type = string
}

variable "subnets" {
  type = map(object({ id = string, cidr = string }))
}

variable "security_group_id" {
  type = string
}

variable "bucket" {
  type = string
}

variable "ecr_repository_url" {
  type = string
}

variable "ecr_registry" {
  type = string
}

variable "target_group_arn" {
  type = string
}

variable "node_port" {
  type = number
}

variable "server_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "agent_instance_type" {
  type    = string
  default = "t3.small"
}

variable "k3s_channel" {
  type    = string
  default = "stable"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

locals {
  server_ip = cidrhost(var.subnets["app-a"].cidr, 10)
  template_vars = {
    prefix       = var.prefix
    region       = var.region
    bucket       = var.bucket
    ecr_repo     = var.ecr_repository_url
    ecr_registry = var.ecr_registry
    server_ip    = local.server_ip
    node_port    = var.node_port
    k3s_channel  = var.k3s_channel
    common       = file("${path.module}/common.sh")
  }
  nodes = {
    server = {
      subnet   = "app-a"
      type     = var.server_instance_type
      ip       = local.server_ip
      template = "server.sh.tftpl"
    }
    agent = {
      subnet   = "app-b"
      type     = var.agent_instance_type
      ip       = null
      template = "agent.sh.tftpl"
    }
  }
}

resource "aws_instance" "node" {
  for_each = local.nodes

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = each.value.type
  subnet_id              = var.subnets[each.value.subnet].id
  private_ip             = each.value.ip
  vpc_security_group_ids = [var.security_group_id] # only here, not in a launch template (lesson 11)
  iam_instance_profile   = "LabInstanceProfile"    # no cloud keys on the node or in pods

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 2          # pods (one hop more) can use the node role for S3
    http_endpoint               = "enabled"
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
    volume_size = 25
  }

  user_data                   = templatefile("${path.module}/${each.value.template}", local.template_vars)
  user_data_replace_on_change = true # a changed bootstrap builds a fresh node, never a half-booted one

  tags = {
    Name = "${var.prefix}-k3s-${each.key}"
    Role = "k3s-${each.key}"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_lb_target_group_attachment" "node" {
  for_each = aws_instance.node

  target_group_arn = var.target_group_arn
  target_id        = each.value.id
}

output "server_id" {
  value = aws_instance.node["server"].id
}

output "agent_id" {
  value = aws_instance.node["agent"].id
}

output "server_ip" {
  value = local.server_ip
}
