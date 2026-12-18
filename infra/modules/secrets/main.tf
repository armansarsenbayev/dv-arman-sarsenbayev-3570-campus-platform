# SSM Parameter Store SecureString PLACEHOLDERS for every secret.
# Terraform never knows the real values, so they are not in the state:
# ops/set-secrets.sh generates strong values (>= 14 chars with a symbol)
# and writes them with put-parameter --overwrite. ignore_changes keeps
# Terraform from resetting them on the next apply.

variable "prefix" {
  type = string
}

locals {
  placeholder = "PLACEHOLDER-set-by-ops-set-secrets.sh"
  parameters = {
    "db/admin_password"      = "PostgreSQL role admin (DDL, owns the tables)"
    "db/app_rw_password"     = "PostgreSQL role app_rw (DML only), used by the app"
    "db/app_ro_password"     = "PostgreSQL role app_ro (SELECT only), used by Grafana and reports"
    "app/secret_key"         = "App SECRET_KEY (>= 32 chars)"
    "k3s/token"              = "k3s cluster join token"
    "grafana/admin_password" = "Grafana admin user"
  }
}

resource "aws_ssm_parameter" "this" {
  for_each = local.parameters

  name        = "/${var.prefix}/${each.key}"
  description = each.value
  type        = "SecureString" # encrypted with the AWS managed key alias/aws/ssm
  value       = local.placeholder

  lifecycle {
    ignore_changes = [value]
  }
}

output "parameter_names" {
  description = "Names only, never values"
  value       = [for p in aws_ssm_parameter.this : p.name]
}

output "placeholder" {
  value = local.placeholder
}
