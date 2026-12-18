# Personal variant of Sarsenbayev Arman (s23069008), CSS4003 DevOps 2 final project.
# This file is the single source of truth for the variant. It holds no secrets.
# tests/test_variant_policy.py fails if any other copy of these values drifts.

prefix = "dv-arman-sarsenbayev-3570"
region = "us-east-1"
owner  = "Sarsenbayev Arman s23069008"

theme                   = "Tutoring sessions"
vpc_cidr                = "10.221.0.0/16"
db_engine               = "postgresql"
clickhouse_required     = false
cluster                 = "k3s-2-nodes" # variant managed-k8s-if-credits, fallback explained in ADR 0001
logging_stack           = "cloud-logging-fluentbit"
password_min_length     = 14
password_require_symbol = true
hpa_cpu_target          = 50
alert_error_rate_pct    = 2
alert_p95_ms            = 400
backup_cron_utc         = "11 5 * * *"
backup_retention_days   = 30
