#!/usr/bin/env bash
# Open a monitoring UI on this laptop through SSM port forwarding (no public port, no SSH).
#   scripts/port-forward.sh grafana        http://localhost:3000
#   scripts/port-forward.sh prometheus     http://localhost:9090
#   scripts/port-forward.sh alertmanager   http://localhost:9093
# Keep the terminal open while you use the UI; Ctrl+C closes the tunnel.
# Grafana login: admin / the value of /dv-arman-sarsenbayev-3570/grafana/admin_password.
# Copy it to the Windows clipboard without printing it:
#   aws ssm get-parameter --name /dv-arman-sarsenbayev-3570/grafana/admin_password \
#     --with-decryption --query Parameter.Value --output text | tr -d '\n' | clip.exe
set -euo pipefail
export AWS_PAGER=""
REGION="${AWS_DEFAULT_REGION:-us-east-1}"
PREFIX="${PREFIX:-dv-arman-sarsenbayev-3570}"

case "${1:-}" in
  grafana) REMOTE=30300; LOCAL=3000 ;;
  prometheus) REMOTE=30090; LOCAL=9090 ;;
  alertmanager) REMOTE=30093; LOCAL=9093 ;;
  *) echo "Usage: $(basename "$0") grafana|prometheus|alertmanager" >&2; exit 2 ;;
esac
command -v session-manager-plugin >/dev/null || { echo "port-forward: ERROR: install the AWS Session Manager plugin" >&2; exit 1; }

ID=$(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:Name,Values=$PREFIX-k3s-server" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
[ -n "$ID" ] && [ "$ID" != None ] || { echo "port-forward: ERROR: no running $PREFIX-k3s-server" >&2; exit 1; }

echo "$1: http://localhost:$LOCAL  (server $ID port $REMOTE), Ctrl+C to stop"
aws ssm start-session --region "$REGION" --target "$ID" \
  --document-name AWS-StartPortForwardingSession \
  --parameters "{\"portNumber\":[\"$REMOTE\"],\"localPortNumber\":[\"$LOCAL\"]}"
