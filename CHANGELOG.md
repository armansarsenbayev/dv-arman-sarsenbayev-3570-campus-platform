# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-12-19

### Added

- Home page and `/info` show a tagline for the Tutoring sessions theme (#34).
- `scripts/port-forward.sh`: Grafana, Prometheus and Alertmanager through SSM port forwarding (#32).
- `ops/teardown-check.sh`: lists every project resource left after `terraform destroy`, optional cleanup of runtime leftovers.
- README: architecture diagram, deploy from zero, roll back, operate, troubleshooting, cost estimate.
- ADRs 0001 to 0005: k3s instead of EKS, Fluent Bit to CloudWatch, PostgreSQL on its own VM, backups, secrets and CI auth.
- Evidence for the drills: node drain, rolling update, rollback, alert fired, rotation, DB isolation, destroy and apply from zero.

### Fixed

- `scripts/ssm-run.sh` runs remote commands with bash; SSM Run Command used `/bin/sh` (#30).
- `sync-db-passwords.sh` sets `log_statement = 'none'` before `ALTER ROLE` (#30).

### Security

- gitleaks: the public Python release key fingerprint (`GPG_KEY` from the base image) is an accepted false positive, exact value only (#32).

## [0.2.0] - 2026-12-18

### Added

- Terraform state bucket (`infra/bootstrap`) and S3 backend with `use_lockfile`.
- Terraform foundation: VPC 10.221.0.0/16 with public, app and db subnets, one NAT gateway, S3 gateway endpoint, DB NACL.
- Security groups (internet to ALB to nodes to DB), public ALB to the Traefik NodePort 30080.
- S3 bucket with a 30 day lifecycle on `backups/`, ECR repository with immutable tags.
- SSM SecureString placeholders and `ops/set-secrets.sh` that sets strong values without printing them.
- CloudWatch log groups with 30 day retention and a saved request_id query.
- PostgreSQL 18 VM in the private db subnet: roles `admin`, `app_rw`, `app_ro`, scram-sha-256, TLS only, `passwordcheck` with minimum length 14, symbol rule checked before every password change.
- `postgres_exporter` on the DB VM and a daily backup timer at 05:11 UTC to `s3://.../backups/`.
- k3s server and agent on EC2 in private subnets (Terraform + user data), Traefik on NodePort 30080 behind the ALB.
- App manifests: Deployment with 2 replicas, probes, limits, PDB, HPA on CPU 50 %, Ingress; secrets synced from SSM.
- `scripts/release.sh` (build, push, deploy through SSM), `scripts/ssm-run.sh`, `scripts/counter.sh`.
- Monitoring: Prometheus (Alertmanager, node-exporter, kube-state-metrics) and Grafana through the k3s Helm controller; scrapes the app, nodes and postgres_exporter.
- Alert rules: 5xx rate above 2 %, p95 latency above 400 ms, pod restarts, Postgres down, no app replicas.
- Grafana dashboard JSON in the repo (RED, pods and restarts, node CPU and memory, DB health, sessions as app_ro).
- Logging: Fluent Bit DaemonSet ships pod logs and the k3s journal to CloudWatch Logs with the node role; `auto_create_group` off, groups from Terraform with 30 day retention.
- CD: `deploy` workflow on every merge to main (build, push SHA tag, deploy through SSM, smoke test).
- Release: `release` workflow on tags `v*` in the GitHub Environment `production` (approval), semver tag on the tested image.
- Rollback: `rollback` workflow (one run, any tag in ECR); `scripts/gh-lab-secrets.sh on|off` for short-lived lab keys.

### Fixed

- `ops/backup.sh` and `ops/restore.sh` stream through stdout/stdin; pg_dump as postgres could not write into root's private temp directory.

### Removed

- `app/sql/postgres_roles.sql`: replaced by `sql/roles.postgresql.sql` (app_rw no longer gets CREATE).

## [0.1.0] - 2026-12-18

### Added

- Tutoring sessions theme: `APP_NAME` default, optional `tutor`, `starts_at` and `location` fields on items.
- `PASSWORD_REQUIRE_SYMBOL` setting; the checker requires 14 characters and a symbol by default.
- Variant table in the README and variant values in `infra/terraform.tfvars`.
- Evidence checklist in `docs/evidence/CHECKLIST.md`.
- Issue and pull request templates.
- `ops/backup.sh`, `ops/restore.sh`, `ops/healthcheck.sh` with usage, `set -euo pipefail` and exit codes.
- shellcheck job in CI.
- CI gates on every PR: gitleaks (whole history), pip-audit, Trivy config scan, Trivy image scan (HIGH and CRITICAL), password policy job. Actions pinned by commit SHA.
- Password policy drift test over every tracked file.

### Changed

- `.env.example` follows the variant: Tutoring sessions, owner, 14 characters, symbol required.
- `.gitignore` also covers kubeconfig files, Terraform plans and AWS credential files.

[Unreleased]: https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/compare/v0.2.0...v1.0.0
[0.2.0]: https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/releases/tag/v0.1.0
