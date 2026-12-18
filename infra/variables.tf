# ---- Personal variant: values in terraform.tfvars (single source of truth) ----

variable "prefix" {
  description = "Variant resource_prefix: start of every AWS and Kubernetes resource name"
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9-]{3,30}$", var.prefix))
    error_message = "Lowercase letters, digits and dashes only (used in bucket names)."
  }
}

variable "region" {
  description = "AWS region (Learner Lab: us-east-1)"
  type        = string
  default     = "us-east-1"
}

variable "owner" {
  description = "Student name and ID, used for tags and APP_OWNER"
  type        = string
}

variable "theme" {
  description = "Variant theme (APP_NAME)"
  type        = string
}

variable "vpc_cidr" {
  description = "Variant vpc_cidr, a /16"
  type        = string
  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && endswith(var.vpc_cidr, "/16")
    error_message = "vpc_cidr must be a valid /16."
  }
}

variable "db_engine" {
  description = "Variant db_engine (self-hosted)"
  type        = string
  validation {
    condition     = var.db_engine == "postgresql"
    error_message = "This platform runs PostgreSQL."
  }
}

variable "clickhouse_required" {
  description = "Variant clickhouse_required (no: not deployed)"
  type        = bool
}

variable "cluster" {
  description = "Cluster actually built: k3s-2-nodes (fallback of managed-k8s-if-credits, ADR 0001)"
  type        = string
}

variable "logging_stack" {
  description = "Variant logging_stack"
  type        = string
}

variable "password_min_length" {
  description = "Variant password policy: minimum length"
  type        = number
}

variable "password_require_symbol" {
  description = "Variant password policy: a symbol is required"
  type        = bool
}

variable "hpa_cpu_target" {
  description = "Variant HPA CPU target, percent (used in k8s/hpa.yaml, checked by tests)"
  type        = number
}

variable "alert_error_rate_pct" {
  description = "Variant 5xx error rate alert, percent (Prometheus rule)"
  type        = number
}

variable "alert_p95_ms" {
  description = "Variant p95 latency alert, ms (Prometheus rule)"
  type        = number
}

variable "backup_cron_utc" {
  description = "Variant backup schedule in cron syntax, UTC (systemd timer on the DB VM)"
  type        = string
}

variable "backup_retention_days" {
  description = "Variant backup retention: S3 lifecycle on backups/"
  type        = number
}

# ---- Platform settings ----

variable "azs" {
  description = "Two zones: the ALB needs subnets in two zones"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "node_port" {
  description = "Traefik NodePort that the ALB forwards to"
  type        = number
  default     = 30080
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention for pod logs (same as backups: 30 days)"
  type        = number
  default     = 30
}
