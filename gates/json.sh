#!/usr/bin/env bash
# JSON gate: well-formedness via jq (python3 fallback), optional shape check.
#   json.sh <file.json> [required.paths.csv]
#   e.g. json.sh appsettings.json 'Logging.LogLevel,ConnectionStrings'
set -uo pipefail
jf="${1:?usage: json.sh <file.json> [required.paths.csv]}"
req="${2:-}"

emit() { jq -n --arg s "$1" --arg d "$2" '{gate:"json",status:$s,detail:$d}'; }
[ -f "$jf" ] || { emit FAIL "file not found: $jf"; exit 1; }

if command -v jq >/dev/null 2>&1; then
  err="$(jq empty "$jf" 2>&1)" || { emit FAIL "invalid JSON: $err"; exit 1; }
elif command -v python3 >/dev/null 2>&1; then
  err="$(python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$jf" 2>&1)" \
    || { emit FAIL "invalid JSON: $(printf '%s' "$err" | tail -1)"; exit 1; }
else
  emit SKIP "neither jq nor python3 available — JSON was NOT validated"; exit 0
fi

if [ -n "$req" ] && command -v jq >/dev/null 2>&1; then
  missing=""
  old_ifs="$IFS"; IFS=','
  for p in $req; do
    IFS="$old_ifs"
    jq -e "getpath(\$p | split(\".\")) != null" --arg p "$p" "$jf" >/dev/null 2>&1 \
      || missing="$missing $p"
    IFS=','
  done
  IFS="$old_ifs"
  if [ -n "$missing" ]; then
    emit FAIL "valid JSON but required paths missing:$missing"; exit 1
  fi
  emit PASS "valid JSON; required paths present ($req)"; exit 0
fi
emit PASS "valid JSON"
