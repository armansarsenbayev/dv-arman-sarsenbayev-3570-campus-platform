# Evidence checklist

Every rubric item maps to one evidence number. Text output goes to `docs/evidence/SNN-short-name.txt`,
images to `docs/evidence/img/SNN-short-name.png`, GitHub evidence is a URL in the "Evidence" column.
Mask secrets, tokens and e-mail before saving. The AWS account ID is fine.

Status: `todo` / `done` / `n/a`.
Type: `txt` = command output saved with `tee`, `png` = screenshot from a browser or console, `url` = GitHub link.

## 0. Variant (report = 0 if missing)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S00 | Variant table | txt | `infra/terraform.tfvars` + README variant table, policy drift test passing | | todo |

## 1. Linux operations (1 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S01 | Scripts with error handling | txt | `ops/*.sh -h` usage, a wrong call exits non zero with a clear error, shellcheck clean | | todo |
| S02 | Scheduled backups | txt | systemd timer on the DB VM (`OnCalendar=*-*-* 05:11:00 UTC`) and its last successful runs | | todo |
| S03 | Automated VM bootstrap | txt | user data log on server, agent and DB VM ends with "bootstrap done" | | todo |
| S04 | Troubleshooting docs | url | README "Troubleshooting" section | | todo |

## 2. Git workflow (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S05 | Protected main | png | Branch protection: PR required, status check required, force push blocked | | todo |
| S06 | 8+ merged PRs over several days | url | Closed PR list, dates on different days | | todo |
| S07 | Conventional commits | txt | `git log --oneline` of main | | todo |
| S08 | 3 semver Releases + CHANGELOG | url | Releases page (v0.1.0, v0.2.0, v1.0.0), CHANGELOG.md | | todo |
| S09 | gitleaks on full history | txt | `gitleaks detect` over all commits: "no leaks found" | | todo |

## 3. Cloud and network (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S10 | VPC with 10.221.0.0/16 | txt | VPC and subnets (public + private) with prefix names | | todo |
| S11 | Firewall rules | txt | Security group rules: only 80/443 from internet, no port 22 | | todo |
| S12 | DB not reachable from internet | txt | `nc -vz -w 5 <db>` from laptop fails (timeout) | | todo |
| S13 | No keys on VMs | txt | `aws sts get-caller-identity` on a node shows LabRole, `~/.aws` absent, `env` has no keys | | todo |

## 4. Docker and registry (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S14 | Small non-root multi-stage image | txt | `docker images` size, `docker run ... id` shows uid 10001 | | todo |
| S15 | SHA + semver tags in ECR | txt | `aws ecr describe-images` with SHA tag and vX.Y.Z tag on the same digest | | todo |
| S16 | compose still works | txt | `docker compose up` + `curl /readyz` = ready | | todo |

## 5. Orchestration (2.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S17 | k3s 2 nodes | txt | `kubectl get nodes -o wide`: server + agent Ready | | todo |
| S18 | Workloads overview | txt | `kubectl get deploy,svc,ingress,hpa,pvc -A` | | todo |
| S19 | Probes and limits | txt | `kubectl describe deploy` part with probes, requests/limits, 2 replicas | | todo |
| S20 | App by URL | png | Browser: home page with APP_NAME, owner, version, hostname | | todo |
| S21 | HPA 50 % scaling | txt | HPA before, during load (replicas up), after (down) + k6 summary | | todo |
| S22 | Node failure drill | txt | cordon + drain agent, pods move to server, request counter has no errors | | todo |
| S23 | Zero error rolling update | txt | rollout + counter: 0 failed requests | | todo |
| S24 | Rollback | txt | `kubectl rollout history` + undo (or rollback workflow), `/info` shows old version | | todo |
| S25 | ConfigMap and Secret | txt | `kubectl get cm,secret,externalsecret -n <ns>` (no values) | | todo |

## 6. Database (2 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S26 | Self-hosted PostgreSQL | txt | `SELECT version()`, where it runs (VM or StatefulSet) | | todo |
| S27 | Roles and grants | txt | `\du`, `\dp` output | | todo |
| S28 | Least privilege errors | txt | app_ro INSERT denied, app_rw DROP TABLE denied | | todo |
| S29 | Policy in DB | txt | `SHOW password_encryption`, passwordcheck settings, weak password rejected (short + no symbol) | | todo |
| S30 | Policy via endpoint | txt | `curl /api/admin/check-password` weak = false, strong = true | | todo |
| S31 | Backups in S3 + 30 day lifecycle | txt | `aws s3 ls` backup objects + `get-bucket-lifecycle-configuration` (30 days) | | todo |
| S32 | Restore test | txt | count before, drop data, restore, count after = before | | todo |

## 7. Secret management (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S33 | Secrets in SSM | png | Parameter Store list with SecureString type, values hidden | | todo |
| S34 | Delivery to pods | txt | ExternalSecret status SecretSynced, pod mounts `*_FILE` | | todo |
| S35 | Rotation | txt | app_rw password changed in DB + SSM, sha256 before/after differs, app /readyz still ok | | todo |
| S36 | Nothing in git or image | txt | gitleaks + `docker history` without secrets | | todo |

## 8. Security checks (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S37 | All gates green on a PR | url | PR checks: gitleaks, trivy image, pip-audit, trivy config, password policy, lint, tests | | todo |
| S38 | Gates are required | png | Branch protection: required status checks list | | todo |
| S39 | Blocked PR and fix | url | PR with a red gate and "Merging is blocked", then the fix commit green | | todo |
| S40 | Accepted exceptions | url | `.trivyignore` with reasons | | todo |

## 9. Monitoring (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S41 | Targets up | png | Prometheus targets: app pods, node-exporter, postgres_exporter all UP | | todo |
| S42 | Grafana dashboard | png | RED, pods/restarts, node CPU/memory, DB health; JSON in repo | | todo |
| S43 | Alert rules | txt | rules with 2 % 5xx, 400 ms p95, pod restarts, Postgres down | | todo |
| S44 | Alert fired on purpose | png | Alertmanager or Prometheus Alerts page with a FIRING alert | | todo |

## 10. Logging (1 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S45 | Fluent Bit to CloudWatch | txt | DaemonSet pods on both nodes, log group with 30 day retention | | todo |
| S46 | request_id query | png | Logs Insights query filtering one request_id + result rows | | todo |

## 11. CI/CD (2 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S47 | PR CI run | url | workflow run on a PR | | todo |
| S48 | Deploy on main | url | run on main: build, push SHA tag, deploy, rollout ok | | todo |
| S49 | Release with approval | url + png | tag run waiting for approval in Environment "prod", then deployed | | todo |
| S50 | Rollback workflow | url | rollback run + `/info` version after | | todo |
| S51 | No long-lived keys | png | repo Secrets page without AWS keys, runner on the VM uses LabRole | | todo |

## 12. Infrastructure as code (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S52 | Remote state | txt | `terraform init` with S3 backend, `use_lockfile = true` | | todo |
| S53 | Clean plan | txt | `terraform plan`: "No changes" | | todo |
| S54 | Destroy + apply from zero | txt | timed destroy and apply, app answers after | | todo |
| S55 | Secret placeholders | url | Terraform SSM resources with `ignore_changes = [value]` | | todo |

## 13. Documentation (1 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S56 | README with diagram | url | README: diagram, deploy from zero, rollback, troubleshooting, links | | todo |
| S57 | 4+ ADRs | url | `docs/adr/` | | todo |
| S58 | Cost estimate | png | AWS Pricing Calculator summary + link, NAT priced by hand | | todo |
| S59 | Teardown proof | txt | destroy output + `ops/teardown-check.sh` shows nothing left | | todo |
| S60 | Demo video 3 to 5 min | url | video link in README | | todo |
| S61 | Budget | png | Learner Lab budget / AWS Budget | | todo |
