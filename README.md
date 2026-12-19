# Tutoring sessions platform (dv-arman-sarsenbayev-3570)

CSS4003 DevOps 2 final project "My Service in Production", Narxoz University.
Student: **Sarsenbayev Arman** (s23069008). Track: AWS Academy Learner Lab, `us-east-1`.

The app is the course template `campus-app` (FastAPI) themed as **Tutoring sessions**: every item is one
tutoring session with a subject, a tutor, a start time and a room or link. The work of this project is the
platform around the app: Linux operations, Git workflow, AWS network, containers, k3s, a self-hosted
PostgreSQL with roles and backups, secrets in SSM Parameter Store, CI security gates, monitoring,
central logging, CI/CD and Terraform.

- Demo video: Part 1 (app, cluster, CI/CD deploy): `<link part 1>` · Part 2 (monitoring, logs, releases): `<link part 2>`
- Evidence: [`docs/evidence/CHECKLIST.md`](docs/evidence/CHECKLIST.md) (every rubric item → evidence file or link)
- Decisions: [`docs/adr/`](docs/adr/) · Changes: [`CHANGELOG.md`](CHANGELOG.md) · Cost: [Cost and teardown](#cost-and-teardown)

## My variant

All values live in one place, [`infra/terraform.tfvars`](infra/terraform.tfvars). A test fails if any other
copy of the password policy drifts.

| Field | Value | Where it is applied |
| --- | --- | --- |
| theme | Tutoring sessions | `APP_NAME`, item fields (subject, tutor, starts_at, location), this title |
| resource_prefix | `dv-arman-sarsenbayev-3570` | start of every AWS and Kubernetes resource name |
| vpc_cidr | `10.221.0.0/16` | Terraform VPC and subnets |
| db_engine | postgresql | self-hosted PostgreSQL 18 on its own VM in a private subnet |
| clickhouse_required | no | ClickHouse is not deployed |
| cluster | managed-k8s-if-credits | no EKS budget in Learner Lab, so k3s with 2 nodes (ADR 0001) |
| logging_stack | cloud-logging-fluentbit | Fluent Bit DaemonSet to CloudWatch Logs |
| password_min_length | 14 | PostgreSQL `passwordcheck`, app checker, CI password job |
| password_require_symbol | yes | same |
| hpa_cpu_target | 50 % | HorizontalPodAutoscaler |
| alert_error_rate_pct | 2 % | Prometheus alert on the 5xx rate |
| alert_p95_ms | 400 ms | Prometheus alert on p95 latency |
| backup_cron_utc | `11 5 * * *` | systemd timer on the DB VM (05:11 UTC daily) |
| backup_retention_days | 30 | S3 lifecycle rule on `backups/` |

## Architecture

```
                         Internet (only TCP 80 reaches AWS)
                                       |
 VPC 10.221.0.0/16 ------------------- | ------------------------------------------------
 |  public subnets 10.221.0.0/24, 10.221.1.0/24                                         |
 |      [ ALB dv-arman-sarsenbayev-3570-alb ]            [ NAT gateway ] -> egress only |
 |                |  :30080 (NodePort)                         ^                        |
 |  private app subnets 10.221.10.0/24, 10.221.11.0/24          |                        |
 |      +--------------------------+     +---------------------------+                  |
 |      | k3s server (t3.medium)   |     | k3s agent (t3.small)      |                  |
 |      | Traefik, app pod, Prom., |     | Traefik, app pod,         |                  |
 |      | Grafana, Alertmanager,   |     | node-exporter, Fluent Bit |                  |
 |      | Fluent Bit, node-exporter|     |                           |                  |
 |      +------------+-------------+     +-------------+-------------+                  |
 |                   |       TCP 5432 (TLS), only from the nodes SG                     |
 |  private db subnet 10.221.20.0/24                                                    |
 |      [ PostgreSQL 18 VM 10.221.20.10, postgres_exporter :9187, pg-backup.timer ]     |
 |                                                                                      |
 |  S3 gateway endpoint                                                                 |
 ----------------------------------------------------------------------------------------
   AWS services used through the instance role LabInstanceProfile (no keys on any VM):
   ECR (images) · S3 (backups, uploads, deploy files) · SSM Parameter Store (secrets) ·
   SSM Session Manager / Run Command (admin, deploy; no SSH) · CloudWatch Logs (Fluent Bit)

   GitHub Actions: PR -> CI gates (no cloud keys) · main -> CD deploy via SSM ·
   tag v* -> release behind Environment "production" (approval) · rollback workflow
```

- Only the ALB is public. Every VM is in a private subnet, has no public IP and no port 22 rule.
  Admin access is SSM Session Manager; deploys are SSM Run Command.
- PostgreSQL is not in Kubernetes: it has its own VM (ADR 0003). Port 5432 is open only to the
  security group of the k3s nodes, and `pg_hba.conf` accepts only `hostssl` from the two app subnets.
- Secrets live in SSM Parameter Store (SecureString). Terraform creates placeholders only;
  `ops/set-secrets.sh` writes the real values. A sync script on the server turns them into
  Kubernetes Secrets, the app reads them as files (`*_FILE`) (ADR 0005).

## Repository layout

| Path | What |
| --- | --- |
| `app/`, `tests/`, `Dockerfile`, `compose.yaml` | the app, its tests, multi-stage image (non-root, uid 10001), local dev |
| `infra/bootstrap/` | state bucket `dv-arman-sarsenbayev-3570-tfstate` (created once, never destroyed) |
| `infra/` + `infra/modules/` | network, security, storage, registry, secrets, logging, database, cluster, alb |
| `k8s/` | app manifests (Kustomize): Deployment, Service, Ingress, HPA, PDB, ConfigMap |
| `k8s/monitoring/`, `k8s/logging/` | Prometheus + Alertmanager + Grafana, Fluent Bit (k3s HelmChart) |
| `sql/` | roles (`admin`, `app_rw`, `app_ro`) and schema |
| `ops/` | `backup.sh`, `restore.sh`, `healthcheck.sh`, `set-secrets.sh`, `teardown-check.sh` |
| `scripts/` | `release.sh`, `ssm-run.sh`, `port-forward.sh`, `counter.sh`, `gh-lab-secrets.sh` |
| `.github/workflows/` | `ci.yml` (PR gates), `deploy.yml` (main), `release.yml` (tags), `rollback.yml` |
| `load/` | k6 scenario for the HPA test |

## Run it locally

You need Docker with Compose.

```bash
cp .env.example .env            # put fresh passwords in; never commit .env
docker compose up --build       # app + PostgreSQL
curl localhost:8000/readyz      # {"ready":true,...}
make check                      # lint, tests, shellcheck, terraform fmt, gitleaks
```

## Deploy from zero

Run everything in the WSL terminal from the repo root. You need Terraform, AWS CLI v2, Docker,
the Session Manager plugin and `gh`.

1. Learner Lab: **Start Lab**, copy "AWS Details → AWS CLI" into `~/.aws/credentials`, then
   `export AWS_DEFAULT_REGION=us-east-1 AWS_PAGER=""` and check `aws sts get-caller-identity`.
2. Once per account, the state bucket:
   `cd infra/bootstrap && terraform init && terraform apply` (S3 with versioning, encryption,
   `use_lockfile = true` in the main backend).
3. The platform: `cd infra && terraform init && terraform apply` (about 25 min, see S54).
   VMs boot with user data only: the DB VM installs PostgreSQL 18, the k3s server and agent
   install k3s. Both wait until the real secrets are in SSM.
4. Secrets: `bash ops/set-secrets.sh` right after the apply. It generates every password and
   token, checks the policy (14 + symbol) and never prints a value.
5. First deploy: `bash scripts/release.sh` builds the image, pushes it to ECR with the git SHA
   tag, uploads `k8s/` and runs `deploy-app.sh` on the server through SSM. That also installs
   monitoring and logging. After that every merge to `main` deploys by itself (`deploy.yml`).
6. Check: `bash ops/healthcheck.sh http://<alb dns>` where the DNS name comes from
   `aws elbv2 describe-load-balancers --names dv-arman-sarsenbayev-3570-alb --query 'LoadBalancers[0].DNSName' --output text`.
7. CI keys for this Learner Lab session: `bash scripts/gh-lab-secrets.sh on` (short-lived lab
   keys, `off` at the end of the day; see ADR 0005).

Release: push a tag `vX.Y.Z`; `release.yml` waits for approval in the Environment
`production`, then retags the already tested SHA image with the semver tag and deploys it.

## Roll back

One workflow run: **Actions → rollback → Run workflow**, choose **Tags → v0.2.0** as the ref
(the `production` Environment only allows tags) and type the tag to deploy, then approve.
Evidence: S24 (375 of 375 requests ok during the rollback).

Other ways, from the WSL terminal:

```bash
bash scripts/release.sh v0.2.0                     # redeploy an image that is already in ECR
bash scripts/ssm-run.sh server 'kubectl -n dv-arman-sarsenbayev-3570 rollout undo deployment/dv-arman-sarsenbayev-3570-app'
```

## Operate

```bash
bash scripts/ssm-run.sh server 'kubectl get nodes; kubectl -n dv-arman-sarsenbayev-3570 get pods,hpa -o wide'
bash scripts/port-forward.sh grafana        # http://localhost:3000 (admin, password from SSM)
bash scripts/port-forward.sh prometheus     # http://localhost:9090/alerts and /targets
bash scripts/port-forward.sh alertmanager   # http://localhost:9093
aws ssm start-session --target <instance id>   # a shell on any VM, no SSH
```

- Grafana dashboard JSON: [`k8s/monitoring/dashboards/tutoring-platform.json`](k8s/monitoring/dashboards/tutoring-platform.json)
- Alert rules (5xx > 2 %, p95 > 400 ms, pod restarts, Postgres down, replicas missing):
  [`k8s/monitoring/prometheus.yaml`](k8s/monitoring/prometheus.yaml)
- Logs: CloudWatch log groups `/dv-arman-sarsenbayev-3570/pods` and `/nodes` (30 days),
  saved Logs Insights query `dv-arman-sarsenbayev-3570/trace-request-id`.
- Backups: `pg-backup.timer` at 05:11 UTC; restore with `sudo /opt/ops/restore.sh -y` on the DB VM.

## Troubleshooting

When the app is down, go from the outside in.

| Question | Command (where) |
| --- | --- |
| Does the ALB answer? | `curl -v http://<alb dns>/readyz` (laptop). 503 from the app = the DB check failed; 502/504 from the ALB = no healthy target |
| Are the ALB targets healthy? | `aws elbv2 describe-target-health --target-group-arn <arn>` (laptop) |
| Are nodes and pods fine? | `bash scripts/ssm-run.sh server 'kubectl get nodes; kubectl get pods -A -o wide'` |
| Why is a pod not ready? | `kubectl -n dv-arman-sarsenbayev-3570 describe pod <pod>` and `kubectl -n dv-arman-sarsenbayev-3570 logs <pod> --previous` |
| What happened recently? | `kubectl get events -A --sort-by=.lastTimestamp \| tail -20` |
| Is k3s itself running? | `systemctl status k3s` (server) / `systemctl status k3s-agent` (agent), then `journalctl -u k3s -n 100 --no-pager` |
| Is PostgreSQL up? | `bash scripts/ssm-run.sh db 'systemctl status postgresql@18-main --no-pager; ss -tulpn \| grep 5432'` |
| Can the nodes reach the DB? | `bash scripts/ssm-run.sh agent 'timeout 5 bash -c "exec 3<>/dev/tcp/10.221.20.10/5432" && echo open'` |
| Did the boot script fail? | `journalctl -u cloud-final -n 100 --no-pager` and `/var/log/cloud-init-output.log` on the VM |
| Did secrets arrive? | compare `sha256sum`, never print: `kubectl -n dv-arman-sarsenbayev-3570 get secret` and SSM parameter versions |
| Is a port listening on the VM? | `ss -tulpn` |
| Is a deploy stuck? | `kubectl -n dv-arman-sarsenbayev-3570 rollout status deployment/dv-arman-sarsenbayev-3570-app`, then roll back |
| Which request failed? | Logs Insights saved query `trace-request-id` with the `X-Request-ID` header value |

Known traps (all hit during this project):

- `AWS-RunShellScript` runs `/bin/sh`, not bash: `scripts/ssm-run.sh` writes the command to a file and runs it with bash.
- Learner Lab keys can be cancelled before 4 hours (`voc-cancel-cred` explicit deny): start the lab again, copy new keys, `gh-lab-secrets.sh on`, re-run the failed workflow.
- PostgreSQL 18 prints `passwordcheck.min_password_length` as `14B`; read `pg_settings.setting` instead.
- Files changed with `aws s3 cp` by hand lose the default tags; let Terraform deliver them.

## Cost and teardown

Monthly estimate for this stack running 24/7 in `us-east-1` (on-demand, December 2026 prices).
AWS Pricing Calculator: `<calculator link>`. The calculator forces a regional NAT gateway form,
so the NAT gateway is priced by hand.

| Item | Quantity | USD per month |
| --- | --- | --- |
| EC2 t3.medium (k3s server) | 730 h × $0.0416 | 30.37 |
| EC2 t3.small (k3s agent, PostgreSQL VM) | 2 × 730 h × $0.0208 | 30.37 |
| EBS gp3 | 70 GB × $0.08 | 5.60 |
| NAT gateway (by hand) | 730 h × $0.045 + 10 GB × $0.045 | 33.30 |
| Application Load Balancer | 730 h × $0.0225 + about 1 LCU × 730 h × $0.008 | 22.27 |
| Public IPv4 addresses (NAT EIP, 2 for the ALB) | 3 × 730 h × $0.005 | 10.95 |
| CloudWatch Logs | about 2 GB ingested × $0.50, 30 days storage | 1.10 |
| S3 (backups, uploads, deploy files, state) + ECR | under 2 GB | 0.30 |
| SSM Parameter Store standard SecureString, AWS managed KMS key | 6 parameters | 0.00 |
| Data transfer out | about 10 GB × $0.09 | 0.90 |
| **Total** | | **about 135** |

The NAT gateway and the ALB are about 40 % of the bill while the app itself needs very little.
In Learner Lab the stack ran only during work sessions and was destroyed at the end of the day.

Teardown: `terraform destroy` in `infra/`, then `bash ops/teardown-check.sh`, which lists every
resource with the project prefix or tag that still exists (exit code 0 = nothing left). Only
the state bucket stays on purpose. Evidence: S54 (timed destroy and apply from zero), S59.

## Endpoints

| Method and path | What it does |
| --- | --- |
| `GET /` | HTML page with app name, tagline, owner, version and the host that served it |
| `GET /info` | JSON: version, git sha, hostname, db engine, storage backend |
| `GET /healthz` | Liveness: the process is up |
| `GET /readyz` | Readiness: database and storage reachable, else 503 |
| `GET /metrics` | Prometheus metrics |
| `GET/POST /api/items` | List or create tutoring sessions |
| `GET/PUT/DELETE /api/items/{id}` | Read, update or delete one session |
| `POST/GET /api/items/{id}/attachment` | Upload or download a file |
| `POST /api/admin/check-password` | Check a password against the policy (14 chars, symbol required) |

Every setting is an environment variable. Any secret can be read from a file instead:
`NAME_FILE=/path/to/file` (Kubernetes Secrets are mounted this way).
Cloud credentials are never configured: boto3 uses the instance role of the node.
