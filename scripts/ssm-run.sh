#!/usr/bin/env bash
# Run a shell command on a platform VM through SSM Run Command and print its output.
#   scripts/ssm-run.sh server|agent|db 'kubectl get nodes -o wide'
# No SSH and no open ports: the SSM agent on the VM calls out to AWS.
# On the k3s server, kubectl uses /etc/rancher/k3s/k3s.yaml (root only).
set -euo pipefail
export AWS_PAGER=""
REGION="${AWS_DEFAULT_REGION:-us-east-1}"
PREFIX="${PREFIX:-dv-arman-sarsenbayev-3570}"

usage() { echo "Usage: $(basename "$0") server|agent|db '<command>'" >&2; }
[ $# -eq 2 ] || { usage; exit 2; }
case "$1" in
  server) NAME="$PREFIX-k3s-server" ;;
  agent) NAME="$PREFIX-k3s-agent" ;;
  db) NAME="$PREFIX-postgres" ;;
  *) usage; exit 2 ;;
esac

ID=$(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
[ -n "$ID" ] && [ "$ID" != None ] || { echo "ssm-run: ERROR: no running $NAME" >&2; exit 1; }

# AWS-RunShellScript runs the commands with /bin/sh (dash on Ubuntu). We wrap the
# command in a temp file and run it with bash, so bash features (pipefail, [[ ]],
# process substitution) work the same as on a laptop.
# shellcheck disable=SC2016 # the $ belong to the remote script, they must not expand here
PARAMS=$(python3 -c '
import json, sys
cmd = sys.argv[1]
wrapped = ("f=$(mktemp); cat > \"$f\" <<'"'"'SSM_RUN_EOF'"'"'\n" + cmd + "\nSSM_RUN_EOF\n"
           "KUBECONFIG=/etc/rancher/k3s/k3s.yaml bash \"$f\"; rc=$?; rm -f \"$f\"; exit $rc")
print(json.dumps({"commands": [wrapped]}))' "$2")
CMD=$(aws ssm send-command --region "$REGION" --instance-ids "$ID" --document-name AWS-RunShellScript \
  --timeout-seconds 900 --parameters "$PARAMS" --query Command.CommandId --output text)

STATUS=Pending
while [ "$STATUS" = Pending ] || [ "$STATUS" = InProgress ] || [ "$STATUS" = Delayed ]; do
  sleep 3
  STATUS=$(aws ssm get-command-invocation --region "$REGION" --command-id "$CMD" --instance-id "$ID" \
    --query Status --output text 2>/dev/null || echo Pending)
done
aws ssm get-command-invocation --region "$REGION" --command-id "$CMD" --instance-id "$ID" \
  --query StandardOutputContent --output text
ERR=$(aws ssm get-command-invocation --region "$REGION" --command-id "$CMD" --instance-id "$ID" \
  --query StandardErrorContent --output text)
[ -z "$ERR" ] || echo "$ERR" >&2
[ "$STATUS" = Success ]
