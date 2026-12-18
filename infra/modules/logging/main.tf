# CloudWatch log groups owned by Terraform (variant logging_stack: cloud-logging-fluentbit).
# Fluent Bit runs with auto_create_group off, so it never creates a group that
# would block the next apply after a destroy. Retention 30 days = backup retention:
# we can investigate an incident as far back as we can restore data.

variable "prefix" {
  type = string
}

variable "retention_days" {
  type = number
}

resource "aws_cloudwatch_log_group" "pods" {
  name              = "/${var.prefix}/pods"
  retention_in_days = var.retention_days
}

resource "aws_cloudwatch_log_group" "nodes" {
  name              = "/${var.prefix}/nodes"
  retention_in_days = var.retention_days
}

# Saved Logs Insights query: every log line of one request, in time order.
resource "aws_cloudwatch_query_definition" "request_id" {
  name            = "${var.prefix}/trace-request-id"
  log_group_names = [aws_cloudwatch_log_group.pods.name]
  query_string    = <<-EOT
    fields @timestamp, kubernetes.pod_name, log_processed.level, log_processed.method, log_processed.path, log_processed.status, log_processed.duration_ms
    | filter log_processed.request_id = "PASTE_REQUEST_ID"
    | sort @timestamp asc
  EOT
}

output "pods_log_group" {
  value = aws_cloudwatch_log_group.pods.name
}

output "nodes_log_group" {
  value = aws_cloudwatch_log_group.nodes.name
}
