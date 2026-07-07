#!/usr/bin/env bash
# C# gate: dotnet build (+ optional test) against a project/solution dir.
#   csharp.sh <dir|.csproj|.sln>       AIRLOOM_GATE_TEST=1 to also run dotnet test
set -uo pipefail
target="${1:?usage: csharp.sh <dir|.csproj|.sln>}"

json_str() {  # stdin → JSON string literal; must not itself depend on jq
  if command -v jq >/dev/null 2>&1; then jq -Rs .
  elif command -v python3 >/dev/null 2>&1; then python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))'
  else printf '"%s"' "$(sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr '\n\t' '  ' | tr -d '\000-\037')"
  fi
}
emit() { printf '{"gate":"csharp","status":"%s","detail":%s}\n' "$1" "$(printf '%s' "$2" | json_str)"; }

command -v dotnet >/dev/null 2>&1 || { emit SKIP "dotnet CLI not installed — C# work was NOT verified; judge it manually or install the SDK"; exit 0; }
[ -e "$target" ] || { emit FAIL "target does not exist: $target"; exit 1; }

out="$(dotnet build "$target" --nologo -v q 2>&1)"; rc=$?
if [ $rc -ne 0 ]; then
  emit FAIL "dotnet build failed:
$(printf '%s' "$out" | grep -E 'error|Error' | head -20)"
  exit 1
fi

if [ "${AIRLOOM_GATE_TEST:-0}" = "1" ]; then
  tout="$(dotnet test "$target" --nologo -v q --no-build 2>&1)"; trc=$?
  if [ $trc -ne 0 ]; then
    emit FAIL "build passed but dotnet test failed:
$(printf '%s' "$tout" | tail -25)"
    exit 1
  fi
  emit PASS "build + tests green: $(printf '%s' "$tout" | grep -E 'Passed!|Passed:' | head -2)"
else
  emit PASS "dotnet build green (tests not run — set AIRLOOM_GATE_TEST=1)"
fi
