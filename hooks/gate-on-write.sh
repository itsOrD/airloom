#!/usr/bin/env bash
# airloom PostToolUse gate-on-write — instant deterministic feedback on edits
# (policy/rigor.md §1, §7): the model learns from the validator, not from vibes.
#   - .json           always validated (cheap, milliseconds)
#   - .yaml/.yml      syntax-parse only (a YAML file is not necessarily k8s)
#   - .cs             OPT-IN via AIRLOOM_GATE_ON_WRITE=1 (a dotnet build per edit
#                     on a fanless Air is self-sabotage; enable it deliberately)
# Exit 2 = the edit stays, but the gate's words go straight back to the model.
set -uo pipefail
command -v jq >/dev/null 2>&1 || { echo "airloom gate-on-write: jq missing — write-gate DISABLED" >&2; exit 0; }   # fail open, but audibly

HERE="$(cd "$(dirname "$0")" && pwd)"
GATES="$HERE/../gates"

input="$(cat)"
fp="$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)"
[ -n "$fp" ] && [ -f "$fp" ] || exit 0

fail_with() { echo "airloom gate-on-write [$1]: $2" >&2; exit 2; }

case "$fp" in
  *.json)
    out="$("$GATES/json.sh" "$fp" 2>/dev/null)" || fail_with json "$(printf '%s' "$out" | jq -r '.detail' 2>/dev/null || echo 'invalid JSON')" ;;
  *.yaml|*.yml)
    # ruby ships on macOS, but recent dev setups may have python-only; mirror
    # k8s.sh's fallback chain so python-only machines still get YAML feedback.
    if command -v ruby >/dev/null 2>&1; then
      err="$(ruby -ryaml -e 'YAML.load_stream(File.read(ARGV[0]))' "$fp" 2>&1)" \
        || fail_with yaml "$(printf '%s' "$err" | head -3)"
    elif python3 -c 'import yaml' 2>/dev/null; then
      err="$(python3 -c 'import sys,yaml; list(yaml.safe_load_all(open(sys.argv[1])))' "$fp" 2>&1)" \
        || fail_with yaml "$(printf '%s' "$err" | head -3)"
    fi ;;
  *.cs)
    [ "${AIRLOOM_GATE_ON_WRITE:-0}" = "1" ] || exit 0
    case "$fp" in /*) ;; *) exit 0 ;; esac   # relative path would loop dirname at "." forever
    dir="$(dirname "$fp")"
    while [ "$dir" != "/" ]; do
      if ls "$dir"/*.csproj >/dev/null 2>&1; then
        out="$("$GATES/csharp.sh" "$dir" 2>/dev/null)"
        st="$(printf '%s' "$out" | jq -r '.status' 2>/dev/null)"
        [ "$st" = "FAIL" ] && fail_with csharp "$(printf '%s' "$out" | jq -r '.detail' 2>/dev/null)"
        break
      fi
      dir="$(dirname "$dir")"
    done ;;
esac

exit 0
