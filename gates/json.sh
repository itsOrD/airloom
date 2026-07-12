#!/usr/bin/env bash
# JSON gate: well-formedness via jq (python3 fallback), optional shape check.
#   json.sh <file.json> [required.paths.csv]
#   e.g. json.sh appsettings.json 'Logging.LogLevel,ConnectionStrings'
set -uo pipefail
jf="${1:?usage: json.sh <file.json> [required.paths.csv]}"
req="${2:-}"

json_str() {  # stdin → JSON string literal; must not itself depend on jq
  if command -v jq >/dev/null 2>&1; then jq -Rs .
  elif command -v python3 >/dev/null 2>&1; then python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))'
  else printf '"%s"' "$(sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr '\n\t' '  ' | tr -d '\000-\037')"
  fi
}
emit() { printf '{"gate":"json","status":"%s","detail":%s}\n' "$1" "$(printf '%s' "$2" | json_str)"; }
[ -f "$jf" ] || { emit FAIL "file not found: $jf"; exit 1; }

if command -v jq >/dev/null 2>&1; then
  err="$(jq empty "$jf" 2>&1)" || { emit FAIL "invalid JSON: $err"; exit 1; }
elif command -v python3 >/dev/null 2>&1; then
  err="$(python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$jf" 2>&1)" \
    || { emit FAIL "invalid JSON: $(printf '%s' "$err" | tail -1)"; exit 1; }
else
  emit SKIP "neither jq nor python3 available — JSON was NOT validated"; exit 0
fi

if [ -n "$req" ]; then
  missing=""
  if command -v jq >/dev/null 2>&1; then
    old_ifs="$IFS"; IFS=','
    for p in $req; do
      IFS="$old_ifs"
      jq -e "getpath(\$p | split(\".\")) != null" --arg p "$p" "$jf" >/dev/null 2>&1 \
        || missing="$missing $p"
      IFS=','
    done
    IFS="$old_ifs"
  elif command -v python3 >/dev/null 2>&1; then
    # Same check without jq — the gates are a supported jq-less configuration,
    # so a requested path check must never be silently dropped (rigor §11).
    missing="$(python3 - "$jf" "$req" <<'PY'
import json, sys
doc = json.load(open(sys.argv[1]))
miss = []
for p in sys.argv[2].split(','):
    p = p.strip()
    if not p: continue
    cur = doc
    for k in p.split('.'):
        if isinstance(cur, dict) and k in cur: cur = cur[k]
        else: cur = None; break
    if cur is None: miss.append(p)
print(' '.join(miss))
PY
)"
    [ -n "$missing" ] && missing=" $missing"
  else
    emit PASS "valid JSON — required-path check NOT run (need jq or python3): $req"; exit 0
  fi
  if [ -n "$(printf '%s' "$missing" | tr -d '[:space:]')" ]; then
    emit FAIL "valid JSON but required paths missing or null:$missing"; exit 1
  fi
  emit PASS "valid JSON; required paths present ($req)"; exit 0
fi
emit PASS "valid JSON"
