#!/usr/bin/env bash
# airloom gate dispatcher — deterministic evidence, not model opinion.
#
#   gate.sh <kind> <target> [extra...]     kind: csharp | docker | k8s | json | auto
#   gate.sh auto <path>                    route by filename/extension
#
# Output: one JSON object per gate run: {"gate","status":"PASS|FAIL|SKIP","detail"}
# Exit: 0 = PASS or SKIP (SKIP is loud in the JSON, never silent), 1 = FAIL.
#
# The orchestrator feeds "detail" VERBATIM into bounce briefs (policy/contract.md):
# the compiler's words, not a paraphrase.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"

kind="${1:-}"; target="${2:-}"
[ -n "$kind" ] && [ -n "$target" ] || { echo 'usage: gate.sh <csharp|docker|k8s|json|auto> <target> [extra...]' >&2; exit 64; }
shift 2

if [ "$kind" = "auto" ]; then
  base="$(basename "$target")"
  case "$base" in
    *.cs|*.csproj|*.sln) kind=csharp ;;
    Dockerfile|*.dockerfile|Dockerfile.*) kind=docker ;;
    *.yaml|*.yml) kind=k8s ;;
    *.json) kind=json ;;
    *) if [ -d "$target" ]; then kind=csharp; else
         printf '{"gate":"auto","status":"SKIP","detail":"no gate mapped for: %s"}\n' "$(printf '%s' "$target" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"; exit 0
       fi ;;
  esac
fi

case "$kind" in
  csharp|docker|k8s|json) exec "$HERE/$kind.sh" "$target" "$@" ;;
  *) echo "unknown gate kind: $kind" >&2; exit 64 ;;
esac
