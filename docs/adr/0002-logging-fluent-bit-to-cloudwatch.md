# ADR 0002: Fluent Bit DaemonSet to CloudWatch Logs

- Status: accepted
- Date: 2026-12-18

## Context

My variant says `logging_stack = cloud-logging-fluentbit`. Pods move between nodes and
their logs disappear with them, so logs must leave the cluster. I need to follow one
request through the logs (`request_id`).

## Decision

- Fluent Bit runs as a DaemonSet (one pod per node, official Helm chart through the k3s Helm controller).
- It reads `/var/log/containers/*.log` (CRI format) and the k3s journal, adds Kubernetes
  metadata and parses the app's JSON log into `log_processed`.
- It sends to CloudWatch Logs with the node role (IMDSv2, hop limit 2). No keys.
- Terraform creates the log groups `/dv-arman-sarsenbayev-3570/pods` and `/nodes` with
  **30 days** retention, the same as the backup retention. `auto_create_group` is Off, so
  a destroy never leaves a group that Fluent Bit re-created.
- A saved Logs Insights query `trace-request-id` filters `log_processed.request_id`.

## Consequences

- No log server to run inside the small cluster (Loki or Elasticsearch would need memory we do not have).
- CloudWatch costs money per GB ingested; the app logs one line per request, so it is small.
- 30 days: long enough to investigate an incident found in a weekly review, short enough to keep the cost low.
