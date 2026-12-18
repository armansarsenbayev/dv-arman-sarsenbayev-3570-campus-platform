# Self-hosted PostgreSQL on its own VM in the private subnet db-a (variant db_engine: postgresql).
# Why a VM and not a StatefulSet: the node drill drains the k3s agent; the DB must not move (ADR 0003).
# No public IP, no SSH: reach it only from the k3s nodes (SG + NACL) or through SSM.

variable "prefix" {
  type = string
}

variable "region" {
  type = string
}

variable "subnet" {
  type = object({ id = string, cidr = string })
}

variable "app_cidrs" {
  type = list(string)
}

variable "security_group_id" {
  type = string
}

variable "bucket" {
  type = string
}

variable "password_min_length" {
  type = number
}

variable "password_require_symbol" {
  type = bool
}

variable "backup_cron_utc" {
  description = "Variant backup_cron_utc, e.g. \"11 5 * * *\" (only minute and hour are used: daily)"
  type        = string
  validation {
    condition     = can(regex("^[0-9]{1,2} [0-9]{1,2} \\* \\* \\*$", var.backup_cron_utc))
    error_message = "Expected a daily schedule: \"M H * * *\"."
  }
}

variable "pg_version" {
  description = "PostgreSQL major version from PGDG (18 has passwordcheck.min_password_length)"
  type        = string
  default     = "18"
}

variable "instance_type" {
  type    = string
  default = "t3.small"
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
  private_ip = cidrhost(var.subnet.cidr, 10)
  cron       = split(" ", var.backup_cron_utc)
}

resource "aws_instance" "db" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet.id
  private_ip             = local.private_ip
  vpc_security_group_ids = [var.security_group_id]
  iam_instance_profile   = "LabInstanceProfile" # Learner Lab: no own roles; no keys on the VM

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 1
    http_endpoint               = "enabled"
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
    volume_size = 20
  }

  user_data = templatefile("${path.module}/user-data.sh.tftpl", {
    prefix                  = var.prefix
    region                  = var.region
    bucket                  = var.bucket
    pg_version              = var.pg_version
    password_min_length     = var.password_min_length
    password_require_symbol = var.password_require_symbol
    app_cidrs               = join(" ", var.app_cidrs)
    backup_cron             = var.backup_cron_utc
    backup_minute           = format("%02d", tonumber(local.cron[0]))
    backup_hour             = format("%02d", tonumber(local.cron[1]))
  })

  tags = {
    Name = "${var.prefix}-postgres"
    Role = "postgresql"
  }

  # The bootstrap runs once; a new AMI or a template edit must not stop or
  # replace the database server (lesson 14). Rebuild it on purpose with -replace.
  lifecycle {
    ignore_changes = [ami, user_data]
  }
}

output "private_ip" {
  value = aws_instance.db.private_ip
}

output "instance_id" {
  value = aws_instance.db.id
}

output "public_ip" {
  description = "Must be empty: the DB has no public address"
  value       = aws_instance.db.public_ip
}
