#!/usr/bin/env bash
# Back up the PostgreSQL database to S3.
# Runs on the DB VM from the systemd timer (daily 05:11 UTC, variant backup_cron_utc "11 5 * * *").
# S3 lifecycle on backups/ deletes objects after 30 days (variant backup_retention_days).
# Credentials come from the instance role (LabInstanceProfile); no keys on the VM.
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [-b BUCKET] [-d DATABASE] [-h]

Dumps DATABASE with pg_dump (custom format, compressed), checks the dump
and uploads it to s3://BUCKET/backups/DATABASE-<UTC time>.dump

  -b BUCKET    S3 bucket (default: \$BACKUP_BUCKET)
  -d DATABASE  database name (default: \$DB_NAME or "campus")
  -h           show this help

Exit codes: 0 ok, 1 backup failed, 2 wrong usage.
EOF
}

die() { echo "backup: ERROR: $*" >&2; exit 1; }

BUCKET="${BACKUP_BUCKET:-}"
DB="${DB_NAME:-campus}"
while getopts ":b:d:h" opt; do
  case "$opt" in
    b) BUCKET="$OPTARG" ;;
    d) DB="$OPTARG" ;;
    h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
[ -n "$BUCKET" ] || { echo "backup: ERROR: no bucket, use -b or BACKUP_BUCKET" >&2; usage >&2; exit 2; }

for cmd in pg_dump pg_restore aws; do
  command -v "$cmd" >/dev/null || die "$cmd is not installed"
done

# As root (systemd) we run the PostgreSQL tools as the postgres OS user (peer auth, no password).
pg() { if [ "$(id -u)" -eq 0 ]; then runuser -u postgres -- "$@"; else "$@"; fi; }

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
WORK="$(mktemp -d)" # private to the caller (0700)
trap 'rm -rf "$WORK"' EXIT
FILE="$WORK/$DB-$STAMP.dump"

# The tools stream through stdout/stdin; this shell owns the file, so the postgres
# user never needs access to the private temp directory.
echo "backup: dumping database $DB"
pg pg_dump --format=custom --compress=6 "$DB" > "$FILE" || die "pg_dump failed"

SIZE="$(stat -c %s "$FILE")"
[ "$SIZE" -gt 0 ] || die "dump file is empty"
pg pg_restore --list < "$FILE" >/dev/null || die "dump file is not readable by pg_restore"

KEY="backups/$DB-$STAMP.dump"
echo "backup: uploading $SIZE bytes to s3://$BUCKET/$KEY"
aws s3 cp --only-show-errors "$FILE" "s3://$BUCKET/$KEY" || die "upload to S3 failed"

echo "backup: done s3://$BUCKET/$KEY"
