#!/usr/bin/env bash
# Restore the PostgreSQL database from a backup in S3 (made by ops/backup.sh).
# Runs on the DB VM. Destructive: existing objects in the database are replaced.
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") -y [-b BUCKET] [-d DATABASE] [-k KEY | -l] [-h]

Downloads a backup from s3://BUCKET/backups/ and restores it into DATABASE
in one transaction (pg_restore --clean --if-exists --single-transaction).

  -y           confirm: objects in DATABASE are dropped and re-created
  -b BUCKET    S3 bucket (default: \$BACKUP_BUCKET)
  -d DATABASE  database name (default: \$DB_NAME or "campus")
  -k KEY       S3 key to restore, e.g. backups/campus-20261218T051100Z.dump
  -l           restore the latest backup (default)
  -h           show this help

Exit codes: 0 ok, 1 restore failed, 2 wrong usage.
EOF
}

die() { echo "restore: ERROR: $*" >&2; exit 1; }

BUCKET="${BACKUP_BUCKET:-}"
DB="${DB_NAME:-campus}"
KEY=""
CONFIRM=no
while getopts ":yb:d:k:lh" opt; do
  case "$opt" in
    y) CONFIRM=yes ;;
    b) BUCKET="$OPTARG" ;;
    d) DB="$OPTARG" ;;
    k) KEY="$OPTARG" ;;
    l) KEY="" ;;
    h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
[ -n "$BUCKET" ] || { echo "restore: ERROR: no bucket, use -b or BACKUP_BUCKET" >&2; usage >&2; exit 2; }
[ "$CONFIRM" = yes ] || { echo "restore: ERROR: this replaces data in $DB, add -y to confirm" >&2; exit 2; }

for cmd in pg_restore aws; do
  command -v "$cmd" >/dev/null || die "$cmd is not installed"
done

pg() { if [ "$(id -u)" -eq 0 ]; then runuser -u postgres -- "$@"; else "$@"; fi; }

if [ -z "$KEY" ]; then
  # keys contain a sortable UTC time stamp, so the last one is the newest
  # shellcheck disable=SC2016 # backticks are a JMESPath literal, not a shell expansion
  KEY="$(aws s3api list-objects-v2 --bucket "$BUCKET" --prefix "backups/$DB-" \
    --query 'sort_by(Contents || `[]`, &Key)[-1].Key' --output text)" || die "cannot list s3://$BUCKET/backups/"
  [ -n "$KEY" ] && [ "$KEY" != "None" ] || die "no backups of $DB in s3://$BUCKET/backups/"
fi

WORK="$(mktemp -d)" # private to the caller (0700)
trap 'rm -rf "$WORK"' EXIT
FILE="$WORK/restore.dump"

echo "restore: downloading s3://$BUCKET/$KEY"
aws s3 cp --only-show-errors "s3://$BUCKET/$KEY" "$FILE" || die "download failed"
# pg_restore reads the archive on stdin: the postgres user never opens the temp directory
pg pg_restore --list < "$FILE" >/dev/null || die "file is not a valid pg_dump archive"

echo "restore: restoring into database $DB"
pg pg_restore --clean --if-exists --single-transaction --exit-on-error --dbname="$DB" < "$FILE" \
  || die "pg_restore failed, the database was not changed (single transaction)"

echo "restore: done from $KEY"
