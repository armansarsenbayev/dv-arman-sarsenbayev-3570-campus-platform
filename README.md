# Tutoring sessions platform (dv-arman-sarsenbayev-3570)

CSS4003 DevOps 2 final project "My Service in Production", Narxoz University.
Student: **Sarsenbayev Arman** (s23069008). Track: AWS Academy Learner Lab, `us-east-1`.

The app is the course template `campus-app` (FastAPI) themed as **Tutoring sessions**: every item is one
tutoring session with a subject, a tutor, a start time and a room or link. The work of this project is the
platform around the app: Linux operations, Git workflow, AWS network, containers, k3s, a self-hosted
PostgreSQL with roles and backups, secrets in SSM Parameter Store, CI security gates, monitoring,
central logging, CI/CD and Terraform.

## My variant

All values live in one place, [`infra/terraform.tfvars`](infra/terraform.tfvars). A test fails if any other
copy of the password policy drifts.

| Field | Value | Where it is applied |
| --- | --- | --- |
| theme | Tutoring sessions | `APP_NAME`, item fields (subject, tutor, starts_at, location), this title |
| resource_prefix | `dv-arman-sarsenbayev-3570` | start of every AWS and Kubernetes resource name |
| vpc_cidr | `10.221.0.0/16` | Terraform VPC and subnets |
| db_engine | postgresql | self-hosted PostgreSQL on its own VM in a private subnet |
| clickhouse_required | no | ClickHouse is not deployed |
| cluster | managed-k8s-if-credits | no EKS budget in Learner Lab, so k3s with 2 nodes (ADR 0001) |
| logging_stack | cloud-logging-fluentbit | Fluent Bit DaemonSet to CloudWatch Logs |
| password_min_length | 14 | PostgreSQL policy, app checker, CI password job |
| password_require_symbol | yes | same |
| hpa_cpu_target | 50 % | HorizontalPodAutoscaler |
| alert_error_rate_pct | 2 % | Prometheus alert on the 5xx rate |
| alert_p95_ms | 400 ms | Prometheus alert on p95 latency |
| backup_cron_utc | `11 5 * * *` | systemd timer on the DB VM (05:11 UTC daily) |
| backup_retention_days | 30 | S3 lifecycle rule on `backups/` |

## Run it locally

You need Docker with Compose.

```bash
cp .env.example .env            # edit the values; never commit .env
docker compose up --build       # app + PostgreSQL
curl localhost:8000/readyz      # {"ready":true,...}
```

Tests and lint run in Python 3.12:

```bash
make venv && make check
```

## Endpoints

| Method and path | What it does |
| --- | --- |
| `GET /` | HTML page with app name, owner, version and the host that served it |
| `GET /info` | JSON: version, git sha, hostname, db engine, storage backend |
| `GET /healthz` | Liveness: the process is up |
| `GET /readyz` | Readiness: database and storage reachable, else 503 |
| `GET /metrics` | Prometheus metrics |
| `GET/POST /api/items` | List or create tutoring sessions |
| `GET/PUT/DELETE /api/items/{id}` | Read, update or delete one session |
| `POST/GET /api/items/{id}/attachment` | Upload or download a file |
| `POST /api/admin/check-password` | Check a password against the policy (14 chars, symbol required) |

## Configuration

Every setting is an environment variable. Any secret can be read from a file instead:
`NAME_FILE=/path/to/file` (Kubernetes Secrets are mounted this way).
Cloud credentials are never configured: boto3 uses the instance role of the node.

## Project documents

- Evidence checklist: [`docs/evidence/CHECKLIST.md`](docs/evidence/CHECKLIST.md)
- Changelog: [`CHANGELOG.md`](CHANGELOG.md)
