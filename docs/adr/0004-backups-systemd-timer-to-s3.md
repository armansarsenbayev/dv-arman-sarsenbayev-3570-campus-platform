# ADR 0004: Daily pg_dump to S3 from a systemd timer, 30 days retention

- Status: accepted
- Date: 2026-12-18

## Context

Variant: `backup_cron_utc = "11 5 * * *"`, `backup_retention_days = 30`. The database runs
on its own VM (ADR 0003), so a Kubernetes CronJob would need network access and a password
for a role that can read everything.

## Decision

- `pg-backup.timer` on the DB VM: `OnCalendar=*-*-* 05:11:00 UTC`, `Persistent=true`
  (a run missed while the VM was off runs at the next boot).
- It runs `ops/backup.sh`: `pg_dump --format=custom` as the local `postgres` user (peer
  auth, no password), checks the file with `pg_restore --list`, uploads it to
  `s3://dv-arman-sarsenbayev-3570-files/backups/` with the node role.
- S3 lifecycle rule (Terraform): objects under `backups/` expire after **30 days**,
  old versions one day later.
- Restore: `ops/restore.sh -y` (latest backup) or `-k <key>`, with
  `pg_restore --clean --if-exists --single-transaction`, so a failed restore changes nothing.

## Consequences

- Up to 24 hours of data can be lost (RPO 24 h). For tutoring sessions that is acceptable;
  WAL archiving would be the next step.
- The restore is tested: drop data, restore, data is back (evidence S27).
- Backups live in the same account and region; a real system would copy them to another region.
