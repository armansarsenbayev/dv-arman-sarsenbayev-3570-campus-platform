#!/usr/bin/env bash
# Put real secret values into the SSM SecureString placeholders made by Terraform.
# Values are generated here, checked against the variant password policy,
# written through a 0600 temp file (never in command arguments) and never printed.
set -euo pipefail
export AWS_PAGER=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [-r NAME] [-p PREFIX] [-h]

Without -r: every parameter that still holds the Terraform placeholder gets
a new random value. Values that are already set are kept.

  -r NAME    rotate NAME even if it is set, e.g. -r db/app_rw_password
  -p PREFIX  resource prefix (default dv-arman-sarsenbayev-3570)
  -h         show this help

Prints names and the first 12 hex chars of sha256 only, never values.
Exit codes: 0 ok, 1 failed, 2 wrong usage.
EOF
}

PREFIX="dv-arman-sarsenbayev-3570"
REGION="${AWS_DEFAULT_REGION:-us-east-1}"
ROTATE=""
while getopts ":r:p:h" opt; do
  case "$opt" in
    r) ROTATE="$OPTARG" ;;
    p) PREFIX="$OPTARG" ;;
    h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
command -v aws >/dev/null || { echo "set-secrets: ERROR: aws cli missing" >&2; exit 1; }
command -v python3 >/dev/null || { echo "set-secrets: ERROR: python3 missing" >&2; exit 1; }

PLACEHOLDER="PLACEHOLDER-set-by-ops-set-secrets.sh"
NAMES=(db/admin_password db/app_rw_password db/app_ro_password app/secret_key k3s/token grafana/admin_password)
if [ -n "$ROTATE" ]; then
  printf '%s\n' "${NAMES[@]}" | grep -qx "$ROTATE" || { echo "set-secrets: ERROR: unknown name $ROTATE" >&2; exit 2; }
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MIN_LEN="$(sed -nE 's/^password_min_length[[:space:]]*=[[:space:]]*([0-9]+).*/\1/p' "$ROOT/infra/terraform.tfvars")"
[[ "$MIN_LEN" =~ ^[0-9]+$ ]] || { echo "set-secrets: ERROR: password_min_length not found" >&2; exit 1; }

# Passwords: 24 chars with upper, lower, digit and a symbol (variant: 14 + symbol).
# Symbols avoid ' and \ so the value is safe inside psql quoting.
# Tokens (SECRET_KEY, k3s): 48 url-safe chars.
generate() {
  python3 - "$1" "$MIN_LEN" <<'PY'
import secrets, string, sys
kind, min_len = sys.argv[1], int(sys.argv[2])
if kind == "token":
    print(secrets.token_urlsafe(36), end="")
    sys.exit(0)
symbols = "!#%+=_-.:"
pool = string.ascii_letters + string.digits + symbols
length = max(24, min_len)
while True:
    pw = "".join(secrets.choice(pool) for _ in range(length))
    if (any(c.isupper() for c in pw) and any(c.islower() for c in pw)
            and any(c.isdigit() for c in pw) and any(c in symbols for c in pw)):
        print(pw, end="")
        break
PY
}

TMP="$(mktemp -d)"
chmod 700 "$TMP"
trap 'rm -rf "$TMP"' EXIT

current() {
  aws ssm get-parameter --region "$REGION" --name "/$PREFIX/$1" --with-decryption \
    --query Parameter.Value --output text
}

for name in "${NAMES[@]}"; do
  value="$(current "$name")" || { echo "set-secrets: ERROR: /$PREFIX/$name not found (terraform apply first)" >&2; exit 1; }
  if [ "$value" != "$PLACEHOLDER" ] && [ "$name" != "$ROTATE" ]; then
    echo "keep    /$PREFIX/$name (already set)"
    continue
  fi
  case "$name" in
    app/secret_key|k3s/token) kind=token ;;
    *) kind=password ;;
  esac
  new="$(generate "$kind")"
  [ "${#new}" -ge "$MIN_LEN" ] || { echo "set-secrets: ERROR: generated value too short" >&2; exit 1; }
  ( umask 077
    python3 -c 'import json,sys; print(json.dumps({"Name": sys.argv[1], "Value": sys.stdin.read(), "Type": "SecureString", "Overwrite": True}))' \
      "/$PREFIX/$name" <<<"$new" > "$TMP/input.json" )
  # <<< adds a newline: strip it inside the JSON
  python3 - "$TMP/input.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p)); d["Value"] = d["Value"].rstrip("\n"); json.dump(d, open(p, "w"))
PY
  aws ssm put-parameter --region "$REGION" --cli-input-json "file://$TMP/input.json" >/dev/null
  rm -f "$TMP/input.json"
  echo "set     /$PREFIX/$name sha256:$(printf '%s' "$new" | sha256sum | cut -c1-12) length:${#new}"
  unset new
done
echo "set-secrets: done"
