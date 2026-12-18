# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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

[Unreleased]: https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/armansarsenbayev/dv-arman-sarsenbayev-3570-campus-platform/releases/tag/v0.1.0
