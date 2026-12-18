#!/usr/bin/env bash
# CI gate: call /api/admin/check-password with weak and strong examples built
# from the variant (infra/terraform.tfvars). Fails if a weak password passes,
# a strong one fails, or the app reports a different policy than the variant.
set -euo pipefail

usage() { echo "Usage: $(basename "$0") BASE_URL   (e.g. http://localhost:8000)"; }
[ $# -eq 1 ] || { usage >&2; exit 2; }
URL="${1%/}/api/admin/check-password"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TFVARS="$ROOT/infra/terraform.tfvars"

tfvar() { sed -nE "s/^$1[[:space:]]*=[[:space:]]*\"?([^\"#]*)\"?.*/\1/p" "$TFVARS" | tr -d ' '; }
MIN="$(tfvar password_min_length)"
SYMBOL="$(tfvar password_require_symbol)"
[[ "$MIN" =~ ^[0-9]+$ ]] || { echo "password_min_length not found in $TFVARS" >&2; exit 1; }
echo "variant: min length $MIN, symbol required: $SYMBOL"

# pad STRING to LENGTH with CHAR (default x)
pad() { local s="$1" c="${3:-x}"; while [ "${#s}" -lt "$2" ]; do s="$s$c"; done; printf '%s' "$s"; }

# weak: one rule broken each time
WEAK=(
  "$(pad 'Tutor!1' $((MIN - 1)))"   # one character too short
  "password123"                       # common and short
  "$(pad 'tutor!1' "$MIN")"          # no upper case
  "$(pad 'TUTOR!1' "$MIN" X)"        # no lower case
  "$(pad 'Tutor!' "$MIN")"           # no digit
)
[ "$SYMBOL" = true ] && WEAK+=("$(pad 'TutorSession1' "$MIN")") # long enough, no symbol
STRONG=("$(pad 'Tutor!ng-Sess10n' "$MIN")" "$(pad 'Calc#2026Room305' "$MIN")")

FAIL=0
check() { # $1 password, $2 expected ok (true/false)
  local body ok min sym
  body="$(jq -cn --arg p "$1" '{password: $p}' | curl -sf -H 'content-type: application/json' -d @- "$URL")" \
    || { echo "FAIL  no answer from $URL" >&2; FAIL=1; return; }
  ok="$(jq -r .ok <<<"$body")"; min="$(jq -r .min_length <<<"$body")"; sym="$(jq -r .require_symbol <<<"$body")"
  if [ "$min" != "$MIN" ] || [ "$sym" != "$SYMBOL" ]; then
    echo "FAIL  app policy is min=$min symbol=$sym, variant is min=$MIN symbol=$SYMBOL" >&2; FAIL=1
  elif [ "$ok" = "$2" ]; then
    echo "OK    length ${#1} expected ok=$2"
  else
    echo "FAIL  length ${#1} expected ok=$2 got ok=$ok rules=$(jq -c .rules <<<"$body")" >&2; FAIL=1
  fi
}
for p in "${WEAK[@]}"; do check "$p" false; done
for p in "${STRONG[@]}"; do check "$p" true; done
if [ "$FAIL" -ne 0 ]; then
  echo "password policy gate: FAILED" >&2
  exit 1
fi
echo "password policy gate: passed"
