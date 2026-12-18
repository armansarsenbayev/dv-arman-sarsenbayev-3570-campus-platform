#!/usr/bin/env bash
# Copy the current Learner Lab session keys into GitHub Actions secrets and switch
# deploys on. Run after every "Start Lab" (the keys expire after about 4 hours).
#   scripts/gh-lab-secrets.sh        secrets updated, DEPLOY_ENABLED=true
#   scripts/gh-lab-secrets.sh off    secrets deleted, DEPLOY_ENABLED=false
# Learner Lab cannot create the IAM role that GitHub OIDC would assume (ADR 0005),
# so short-lived lab keys in encrypted secrets are the documented fallback.
# Only push, tag and workflow_dispatch workflows read them; PR workflows never do.
# Values go from aws configure to gh on a pipe: never printed, never in arguments.
set -euo pipefail
KEYS="aws_access_key_id aws_secret_access_key aws_session_token"

case "${1:-on}" in
  -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
  off)
    for k in $KEYS; do gh secret delete "$(echo "$k" | tr '[:lower:]' '[:upper:]')" 2>/dev/null || true; done
    gh variable set DEPLOY_ENABLED --body false
    echo "lab keys removed from GitHub, deploys switched off"
    exit 0 ;;
  on) ;;
  *) echo "Usage: $(basename "$0") [on|off]" >&2; exit 2 ;;
esac

aws sts get-caller-identity --query Arn --output text >/dev/null || { echo "gh-lab-secrets: ERROR: local AWS keys do not work" >&2; exit 1; }
for k in $KEYS; do
  v=$(aws configure get "$k")
  [ -n "$v" ] || { echo "gh-lab-secrets: ERROR: $k is empty in ~/.aws/credentials" >&2; exit 1; }
  printf '%s' "$v" | gh secret set "$(echo "$k" | tr '[:lower:]' '[:upper:]')"
  unset v
done
gh variable set DEPLOY_ENABLED --body true
echo "lab keys copied to GitHub secrets, deploys switched on"
