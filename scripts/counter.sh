#!/usr/bin/env bash
# Request counter for the zero-downtime drills (rolling update, node drain, rollback).
#   scripts/counter.sh http://<alb-dns>/api/items [seconds]
# Sends one request every 0.2 s, prints a line every 50 requests and a summary at
# the end (or on Ctrl+C). Any non-2xx answer or timeout counts as failed.
set -uo pipefail
URL="${1:?Usage: counter.sh URL [seconds]}"
DURATION="${2:-0}" # 0 = until Ctrl+C
ok=0; fail=0; start=$(date +%s)
declare -A versions=()

summary() {
  echo
  echo "=== $(date -u +%FT%TZ) total=$((ok + fail)) ok=$ok failed=$fail duration=$(( $(date +%s) - start ))s"
  for v in "${!versions[@]}"; do echo "    version $v: ${versions[$v]} answers"; done
  [ "$fail" -eq 0 ]
  exit $?
}
trap summary INT TERM

while :; do
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 "$URL")
  if [[ "$code" == 2* ]]; then ok=$((ok + 1)); else fail=$((fail + 1)); echo "$(date -u +%T) FAILED http=$code"; fi
  if [ $(( (ok + fail) % 50 )) -eq 0 ]; then
    v=$(curl -s --max-time 3 "${URL%%/api/*}/info" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("version","?"))' 2>/dev/null || echo "?")
    versions[$v]=$(( ${versions[$v]:-0} + 50 ))
    echo "$(date -u +%T) sent=$((ok + fail)) ok=$ok failed=$fail version=$v"
  fi
  if [ "$DURATION" -gt 0 ] && [ $(( $(date +%s) - start )) -ge "$DURATION" ]; then summary; fi
  sleep 0.2
done
