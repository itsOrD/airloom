#!/usr/bin/env bash
# Docker gate: hadolint (if present) then docker build.
#   docker.sh <Dockerfile> [context-dir]     AIRLOOM_GATE_DOCKER_BUILD=0 to lint only
set -uo pipefail
df="${1:?usage: docker.sh <Dockerfile> [context-dir]}"
ctx="${2:-$(dirname "$df")}"

json_str() {  # stdin → JSON string literal; must not itself depend on jq
  if command -v jq >/dev/null 2>&1; then jq -Rs .
  elif command -v python3 >/dev/null 2>&1; then python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))'
  else printf '"%s"' "$(sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr '\n\t' '  ' | tr -d '\000-\037')"
  fi
}
emit() { printf '{"gate":"docker","status":"%s","detail":%s}\n' "$1" "$(printf '%s' "$2" | json_str)"; }
[ -f "$df" ] || { emit FAIL "Dockerfile not found: $df"; exit 1; }

lint_ran=0
lint_note="hadolint not installed (lint skipped)"
if command -v hadolint >/dev/null 2>&1; then
  lout="$(hadolint "$df" 2>&1)"; lrc=$?
  if [ $lrc -ne 0 ]; then
    emit FAIL "hadolint findings:
$(printf '%s' "$lout" | head -20)"
    exit 1
  fi
  lint_ran=1
  lint_note="hadolint clean"
fi

if [ "${AIRLOOM_GATE_DOCKER_BUILD:-1}" = "0" ]; then
  # Lint-only mode: PASS is only earnable if the lint actually ran.
  if [ "$lint_ran" = "1" ]; then emit PASS "$lint_note (build not attempted by request)"; exit 0; fi
  emit SKIP "$lint_note; build not attempted by request — this Dockerfile was NOT validated at all"; exit 0
fi
command -v docker >/dev/null 2>&1 || { emit SKIP "$lint_note; docker CLI not installed — image was NOT built"; exit 0; }
docker info >/dev/null 2>&1 || { emit SKIP "$lint_note; docker daemon not running — image was NOT built"; exit 0; }

bout="$(docker build -q -f "$df" "$ctx" 2>&1)"; brc=$?
if [ $brc -ne 0 ]; then
  emit FAIL "$lint_note; docker build failed:
$(printf '%s' "$bout" | tail -20)"
  exit 1
fi
emit PASS "$lint_note; docker build succeeded ($(printf '%s' "$bout" | tail -1))"
