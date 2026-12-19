# ADR 0005: Secrets from SSM by a sync step; CI with short-lived lab keys

- Status: accepted
- Date: 2026-12-18

## Context

All secrets must live in a cloud secret manager and reach pods without being in git,
images or logs. CI must deploy to AWS without long-lived keys. Learner Lab cannot create
IAM roles or an OIDC provider, so GitHub OIDC is impossible. The lab keys expire after
about 4 hours.

## Decision

Secrets:

- SSM Parameter Store SecureString. Terraform creates only placeholders
  (`ignore_changes = [value]`), `ops/set-secrets.sh` writes strong random values
  (24 characters with a symbol) and prints only a hash prefix.
- A sync step, not External Secrets Operator: `sync-secrets.sh` on the k3s server reads
  SSM with the node role and builds the Kubernetes Secret through files with `umask 077`.
  Every deploy runs it. The app reads `DB_PASSWORD_FILE` and `SECRET_KEY_FILE`.
- k3s runs with `--secrets-encryption`, so Secrets are encrypted at rest.
- Rotation: `ops/set-secrets.sh -r db/app_rw_password`, then `sync-db-passwords.sh app_rw`
  on the DB VM, then `sync-secrets.sh` and `kubectl rollout restart` on the server.

CI:

- `scripts/gh-lab-secrets.sh` copies the current lab session keys into GitHub secrets and
  sets `DEPLOY_ENABLED=true`; `off` deletes them. Keys expire in about 4 hours anyway.
- Only `push`, `tag` and `workflow_dispatch` workflows read them. Pull request workflows
  never get secrets (public repo).
- Deploy goes through SSM Run Command (no SSH, no public Kubernetes API).
- Release on tag `v*` waits for approval in the GitHub Environment `production`.

## Consequences

- No ESO controller to run and explain; the sync is 20 lines of bash.
- A changed secret reaches pods only after a sync and a restart (not automatic).
- In a real AWS account I would use GitHub OIDC with a role limited to ECR push, S3 deploy
  prefix and `ssm:SendCommand` on the server only (see `docs/iam/`).
