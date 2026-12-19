# Evidence checklist

Every rubric item maps to one evidence number. Text output goes to `docs/evidence/SNN-short-name.txt`,
images to `docs/evidence/img/SNN-short-name.png`, GitHub evidence is a URL in the "Evidence" column.
Mask secrets, tokens and e-mail before saving. The AWS account ID is fine.

Status: `todo` / `done` / `n/a`.
Type: `txt` = command output saved with `tee`, `png` = screenshot from a browser or console, `url` = GitHub link.

## 0. Variant (report = 0 if missing)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S00 | Variant table | txt | `infra/terraform.tfvars` + README variant table, policy drift test passing | `S00-variant.txt` + README variant table | done |

## 1. Linux operations (1 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S01 | Scripts with error handling | txt | `ops/*.sh -h` usage, a wrong call exits non zero with a clear error, shellcheck clean | `S01-ops-scripts.txt` | done |
| S02 | Scheduled backups | txt | systemd timer on the DB VM (`OnCalendar=*-*-* 05:11:00 UTC`) and its last successful runs | `S02-backup-timer.txt` | done |
| S03 | Automated VM bootstrap | txt | user data log on server, agent and DB VM ends with "bootstrap done" | `S03-bootstrap-logs.txt` | done |
| S04 | Troubleshooting docs | url | README "Troubleshooting" section | README section Troubleshooting | done (in docs PR) |

## 2. Git workflow (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S05 | Protected main | png | Branch protection: PR required, status check required, force push blocked | png by Arman (branch protection) | done |
| S06 | 8+ merged PRs over several days | url | Closed PR list, dates on different days | https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/pulls?q=is%3Apr+is%3Amerged : 17 merged on 2026-12-18, docs PR on 2026-12-19 | todo (second day tomorrow) |
| S07 | Conventional commits | txt | `git log --oneline` of main | `S07-conventional-commits.txt` | done |
| S08 | 3 semver Releases + CHANGELOG | url | Releases page (v0.1.0, v0.2.0, v1.0.0), CHANGELOG.md | | todo |
| S09 | gitleaks on full history | txt | `gitleaks detect` over all commits: "no leaks found" | `S09-gitleaks-history.txt` | done |

## 3. Cloud and network (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S10 | VPC with 10.221.0.0/16 | txt | VPC and subnets (public + private) with prefix names | `S10-vpc-subnets.txt` | done |
| S11 | Firewall rules | txt | Security group rules: only 80/443 from internet, no port 22 | `S11-firewall-rules.txt` | done |
| S12 | DB not reachable from internet | txt | `nc -vz -w 5 <db>` from laptop fails (timeout) | `S12-db-not-public.txt` | done |
| S13 | No keys on VMs | txt | `aws sts get-caller-identity` on a node shows LabRole, `~/.aws` absent, `env` has no keys | `S13-no-keys-on-vms.txt` | done |

## 4. Docker and registry (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S14 | Small non-root multi-stage image | txt | `docker images` size, `docker run ... id` shows uid 10001 | `S14-image-size-nonroot.txt` | done |
| S15 | SHA + semver tags in ECR | txt | `aws ecr describe-images` with SHA tag and vX.Y.Z tag on the same digest | `S15-ecr-sha-and-semver.txt` | done |
| S16 | compose still works | txt | `docker compose up` + `curl /readyz` = ready | `S16-compose-local.txt` | done |

## 5. Orchestration (2.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S17 | k3s 2 nodes | txt | `kubectl get nodes -o wide`: server + agent Ready | `S17-k3s-nodes.txt` | done |
| S18 | Workloads overview | txt | `kubectl get deploy,svc,ingress,hpa,pvc -A` | `S18-workloads.txt` | done |
| S19 | Probes and limits | txt | `kubectl describe deploy` part with probes, requests/limits, 2 replicas | `S19-probes-limits.txt` | done |
| S20 | App by URL | png | Browser: home page with APP_NAME, owner, version, hostname | `S20-app-through-alb.txt` + png by Arman in `docs/evidence/img/` (path to confirm) | done |
| S21 | HPA 50 % scaling | txt | HPA before, during load (replicas up), after (down) + k6 summary | `S21-hpa-scaling.txt` | done |
| S22 | Node failure drill | txt | cordon + drain agent, pods move to server, request counter has no errors | `S22-node-drain.txt` | done |
| S23 | Zero error rolling update | txt | rollout + counter: 0 failed requests | `S23-rolling-update.txt`; https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/actions/runs/50291437813 | done |
| S24 | Rollback | txt | `kubectl rollout history` + undo (or rollback workflow), `/info` shows old version | `S24-rollback.txt` | done |
| S25 | ConfigMap and Secret | txt | `kubectl get cm,secret,externalsecret -n <ns>` (no values) | `S25-configmap-secret.txt` | done |

## 6. Database (2 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S26 | Self-hosted PostgreSQL | txt | `SELECT version()`, where it runs (VM or StatefulSet) | `S26-postgresql-self-hosted.txt` | done |
| S27 | Roles and grants | txt | `\du`, `\dp` output | `S27-roles-grants.txt` | done |
| S28 | Least privilege errors | txt | app_ro INSERT denied, app_rw DROP TABLE denied | `S28-least-privilege.txt` | done |
| S29 | Policy in DB | txt | `SHOW password_encryption`, passwordcheck settings, weak password rejected (short + no symbol) | `S29-policy-in-db.txt` | done |
| S30 | Policy via endpoint | txt | `curl /api/admin/check-password` weak = false, strong = true | `S30-policy-endpoint.txt` | done |
| S31 | Backups in S3 + 30 day lifecycle | txt | `aws s3 ls` backup objects + `get-bucket-lifecycle-configuration` (30 days) | `S31-backups-lifecycle.txt` | done |
| S32 | Restore test | txt | count before, drop data, restore, count after = before | `S32-restore-test.txt` | done |

## 7. Secret management (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S33 | Secrets in SSM | png | Parameter Store list with SecureString type, values hidden | `S33-set-secrets.txt` + png by Arman in `docs/evidence/img/` (path to confirm) | done |
| S34 | Delivery to pods | txt | ExternalSecret status SecretSynced, pod mounts `*_FILE` | `S34-secret-delivery.txt` (sync script, not ESO: SSM -> Kubernetes Secret -> files 0440 -> *_FILE; sha256 SSM = Secret) | done |
| S35 | Rotation | txt | app_rw password changed in DB + SSM, sha256 before/after differs, app /readyz still ok | `S35-rotation.txt` | done |
| S36 | Nothing in git or image | txt | gitleaks + `docker history` without secrets | `S36-nothing-in-git-or-image.txt` + S09; accepted exception: GPG_KEY (public Python release key fingerprint from the base image) allowlisted in `.gitleaks.toml` with the reason | done |

## 8. Security checks (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S37 | All gates green on a PR | url | PR checks: gitleaks, trivy image, pip-audit, trivy config, password policy, lint, tests | PR #34 all 7 gates green: https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/pull/34/checks ; run https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/actions/runs/50307362985 | done |
| S38 | Gates are required | png | Branch protection: required status checks list | png by Arman in `docs/evidence/img/` (path to confirm) | done |
| S39 | Blocked PR and fix | url | PR with a red gate and "Merging is blocked", then the fix commit green | https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/pull/18 (blocked twice: ruff S603/S607, then policy drift in .env.example; fixed and merged) | done |
| S40 | Accepted exceptions | url | `.trivyignore` with reasons | [.trivyignore](https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/blob/main/.trivyignore): AWS-0053, AWS-0054, AWS-0104, KSV-0109 with reasons | done |

## 9. Monitoring (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S41 | Targets up | png | Prometheus targets: app pods, node-exporter, postgres_exporter all UP | `S41-prometheus-targets.txt` + png by Arman in `docs/evidence/img/` (path to confirm) | done |
| S42 | Grafana dashboard | png | RED, pods/restarts, node CPU/memory, DB health; JSON in repo | png by Arman in `docs/evidence/img/` (path to confirm); dashboard JSON `k8s/monitoring/dashboards/tutoring-platform.json` | done |
| S43 | Alert rules | txt | rules with 2 % 5xx, 400 ms p95, pod restarts, Postgres down | `S43-alert-rules.txt` | done |
| S44 | Alert fired on purpose | png | Alertmanager or Prometheus Alerts page with a FIRING alert | `S44-alert-fired.txt` + S44a (Prometheus FIRING), S44b (Alertmanager), png by Arman in `docs/evidence/img/` (path to confirm) | done |

## 10. Logging (1 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S45 | Fluent Bit to CloudWatch | txt | DaemonSet pods on both nodes, log group with 30 day retention | `S45-fluent-bit-cloudwatch.txt` | done |
| S46 | request_id query | png | Logs Insights query filtering one request_id + result rows | `S46-request-id-query.txt` + png by Arman in `docs/evidence/img/` (path to confirm) | done |

## 11. CI/CD (2 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S47 | PR CI run | url | workflow run on a PR | https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/actions/runs/50307362985 (ci.yml on PR #34) | done |
| S48 | Deploy on main | url | run on main: build, push SHA tag, deploy, rollout ok | https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/actions/runs/50283480253 (merge of #27: build, ECR tag c13d1d5e855f, SSM deploy, smoke test) | done |
| S49 | Release with approval | url + png | tag run waiting for approval in Environment "prod", then deployed | https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/actions/runs/50284484250 (tag v0.2.0, approved by armansarsenbayev in production, deployed, /info = v0.2.0); png S49a waiting, S49b approved, S49c Environment settings | done (png by Arman) |
| S50 | Rollback workflow | url | rollback run + `/info` version after | https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/actions/runs/50292152421 (rollback.yml from tag v0.2.0, approved in production) | done |
| S51 | No long-lived keys | png | repo Secrets page without AWS keys, runner on the VM uses LabRole | png by Arman in `docs/evidence/img/` (path to confirm) | done |

## 12. Infrastructure as code (1.5 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S52 | Remote state | txt | `terraform init` with S3 backend, `use_lockfile = true` | `S52-terraform-init-s3-backend.txt` | done |
| S53 | Clean plan | txt | `terraform plan`: "No changes" | `S53-terraform-plan-clean.txt` | done |
| S54 | Destroy + apply from zero | txt | timed destroy and apply, app answers after | `S54-destroy-apply-from-zero.txt`: destroy 375 s, apply 364 s, deploy 411 s, restore ok, plan clean | done |
| S55 | Secret placeholders | url | Terraform SSM resources with `ignore_changes = [value]` | [infra/modules/secrets/main.tf](https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/blob/main/infra/modules/secrets/main.tf) | done |

## 13. Documentation (1 pt)

| No. | Rubric item | Type | What it must show | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| S56 | README with diagram | url | README: diagram, deploy from zero, rollback, troubleshooting, links | README: diagram, deploy from zero, roll back, troubleshooting, links | done (in docs PR) |
| S57 | 4+ ADRs | url | `docs/adr/` | `docs/adr/` 0001 to 0005 | done (in docs PR) |
| S58 | Cost estimate | png | AWS Pricing Calculator summary + link, NAT priced by hand | | todo |
| S59 | Teardown proof | txt | destroy output + `ops/teardown-check.sh` shows nothing left | `S59-teardown-check-1.txt` (after the 1st destroy) + `S59-teardown-final.txt` (evening destroy 415 s, nothing left, lab keys off) | done |
| S60 | Demo video 3 to 5 min | url | video link in README | | todo |
| S61 | Budget | png | Learner Lab budget / AWS Budget | png by Arman in `docs/evidence/img/` (path to confirm) | done |
