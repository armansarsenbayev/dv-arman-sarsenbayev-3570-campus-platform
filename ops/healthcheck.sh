#!/usr/bin/env bash
# Check that the app answers: liveness, readiness (DB + storage) and version.
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [-t SECONDS] [-k] URL

Checks URL/healthz, URL/readyz and URL/info, prints the result of each.

  URL          base URL, e.g. http://dv-arman-sarsenbayev-3570-alb-123.us-east-1.elb.amazonaws.com
  -t SECONDS   timeout per request (default 5)
  -k           accept a self-signed TLS certificate
  -h           show this help

Exit codes: 0 healthy, 1 unhealthy, 2 wrong usage.
EOF
}

TIMEOUT=5
INSECURE=()
while getopts ":t:kh" opt; do
  case "$opt" in
    t) TIMEOUT="$OPTARG" ;;
    k) INSECURE=(-k) ;;
    h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
[ $# -eq 1 ] || { usage >&2; exit 2; }
[[ "$TIMEOUT" =~ ^[0-9]+$ ]] || { echo "healthcheck: ERROR: -t needs a number" >&2; exit 2; }
command -v curl >/dev/null || { echo "healthcheck: ERROR: curl is not installed" >&2; exit 1; }

BASE="${1%/}"
FAILED=0

check() {
  local path="$1" code
  code="$(curl -s "${INSECURE[@]}" -o /dev/null -w '%{http_code}' --max-time "$TIMEOUT" "$BASE$path" || true)"
  if [ "$code" = 200 ]; then
    echo "OK    $path ($code)"
  else
    echo "FAIL  $path (${code:-no answer})" >&2
    FAILED=1
  fi
}

check /healthz
check /readyz
check /info
if [ "$FAILED" -eq 0 ]; then
  echo "version: $(curl -s "${INSECURE[@]}" --max-time "$TIMEOUT" "$BASE/info")"
  echo "healthcheck: healthy"
else
  echo "healthcheck: UNHEALTHY" >&2
  exit 1
fi
