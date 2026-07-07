#!/usr/bin/env bash
# airloom eval — run the task set against local workers, gate everything gateable,
# produce a scorecard. This is how "is my local model good enough?" becomes a number.
#
#   ./run-eval.sh [--only NN] [--role-override role]
#
# Task file format (eval/tasks/*.md):
#   #> role: fast|coder|reviewer|heavy
#   #> gate: csharp-snippet|docker|k8s|json|grep|none
#   #> gate_args: <gate-specific: json paths csv, grep pattern, ...>
#   #> contract: yes|no
#   #> timeout: seconds
#   <blank line, then the brief body>
#
# Honest accounting (policy/rigor.md §11): gates that can't run report SKIP,
# and SKIP is counted separately from PASS — a skipped gate is not a green gate.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
BRIDGE="$ROOT/bridge/ollama-task.sh"
GATES="$ROOT/gates"

only=""; role_override=""
while [ $# -gt 0 ]; do
  case "$1" in
    --only) only="${2:?}"; shift 2 ;;
    --role-override) role_override="${2:?}"; shift 2 ;;
    *) echo "usage: run-eval.sh [--only NN] [--role-override role]" >&2; exit 64 ;;
  esac
done

stamp="$(date +%Y%m%d-%H%M%S)"
RES="$HERE/results/$stamp"
mkdir -p "$RES"
SCORE="$RES/scorecard.md"
{
  echo "# airloom eval — $stamp"
  echo
  echo "| task | role | transport | conformance | gate | tok/s | wall(s) |"
  echo "|---|---|---|---|---|---|---|"
} > "$SCORE"

pass=0; fail=0; skip=0; nogate=0; terr=0; total=0

if [ -n "$only" ]; then
  matches=0
  for f in "$HERE"/tasks/*.md; do case "$(basename "$f" .md)" in "$only"*) matches=$((matches+1)) ;; esac; done
  [ "$matches" -gt 0 ] || { echo "no eval task matches --only '$only' (tasks live in $HERE/tasks/)" >&2; exit 1; }
fi

for f in "$HERE"/tasks/*.md; do
  [ -f "$f" ] || continue
  name="$(basename "$f" .md)"
  if [ -n "$only" ]; then case "$name" in "$only"*) ;; *) continue ;; esac; fi
  total=$((total+1))

  # tr -d '\r' so a task file saved with CRLF endings doesn't yield 'coder\r'
  # (a ghost 404 on the model name) or trailing-\r gate patterns.
  hdr() { sed -n "s/^#> $1: *//p" "$f" | head -1 | tr -d '\r'; }
  role="$(hdr role)"; gate="$(hdr gate)"; gate_args="$(hdr gate_args)"
  contract="$(hdr contract)"; timeout="$(hdr timeout)"
  [ -n "$role_override" ] && role="$role_override"
  : "${role:=coder}" "${gate:=none}" "${contract:=yes}" "${timeout:=420}"

  echo "==> $name  (role=$role gate=$gate)"
  cflag=""; [ "$contract" = "yes" ] && cflag="--contract"

  # strip both the header lines and any CRLF from the brief body
  grep -v '^#>' "$f" | tr -d '\r' | "$BRIDGE" run --role "$role" --brief - --task-id "$name" \
      --timeout "$timeout" $cflag > "$RES/$name.json"
  brc=$?
  # // "parse_error" inside jq covers an empty/zero-byte file too (bare jq -r
  # on /dev/null returns success with no output, so the outer || never fires).
  transport="$(jq -r '.transport // "parse_error"' "$RES/$name.json" 2>/dev/null || echo parse_error)"
  [ -n "$transport" ] || transport=parse_error
  conformance="$(jq -r '.conformance // "-"' "$RES/$name.json" 2>/dev/null || echo -)"
  toks="$(jq -r '.metrics.tok_s // 0' "$RES/$name.json" 2>/dev/null || echo 0)"
  wall="$(jq -r '.metrics.wall_s // 0' "$RES/$name.json" 2>/dev/null || echo 0)"

  if [ "$transport" != "ok" ]; then
    terr=$((terr+1))
    echo "| $name | $role | **$transport** | - | - | - | $wall |" >> "$SCORE"
    echo "    transport: $transport (rc=$brc) — see $RES/$name.json"
    continue
  fi

  # Artifact = contract.output when present, else raw_output; then prefer the
  # first fenced code block if the worker wrapped it despite instructions.
  jq -r 'if (.contract != null and (.contract.output // "") != "") then .contract.output else .raw_output end' \
    "$RES/$name.json" > "$RES/$name.raw"
  awk 'f&&/^```/{exit} f{print} /^```/{f=1}' "$RES/$name.raw" > "$RES/$name.fenced"
  if [ -s "$RES/$name.fenced" ]; then cp "$RES/$name.fenced" "$RES/$name.artifact"
  else cp "$RES/$name.raw" "$RES/$name.artifact"; fi

  gstatus="-"
  case "$gate" in
    none) gstatus="n/a"; nogate=$((nogate+1)) ;;
    csharp-snippet)
      cp -R "$ROOT/eval/fixtures/EvalProj" "$RES/$name.proj"
      cp "$RES/$name.artifact" "$RES/$name.proj/Generated.cs"
      g="$("$GATES/csharp.sh" "$RES/$name.proj" 2>&1)" ;;
    docker)  # lint-only by default in evals (full builds pull GB-scale base images);
             # AIRLOOM_EVAL_DOCKER_BUILD=1 to build for real
      g="$(AIRLOOM_GATE_DOCKER_BUILD="${AIRLOOM_EVAL_DOCKER_BUILD:-0}" "$GATES/docker.sh" "$RES/$name.artifact" 2>&1)" ;;
    k8s)    g="$("$GATES/k8s.sh" "$RES/$name.artifact" 2>&1)" ;;
    json)   g="$("$GATES/json.sh" "$RES/$name.artifact" ${gate_args:+"$gate_args"} 2>&1)" ;;
    grep)
      if [ -z "$gate_args" ]; then
        g='{"gate":"grep","status":"SKIP","detail":"gate_args missing — an empty pattern would match anything, which is not a gate"}'
      elif head -1 "$RES/$name.artifact" | grep -qE "$gate_args"; then
        g='{"gate":"grep","status":"PASS","detail":"first line matches required pattern"}'
      else
        g="$(jq -n --arg d "first line does not match pattern: $gate_args" '{gate:"grep",status:"FAIL",detail:$d}')"
      fi ;;
    *) g="$(jq -n --arg k "$gate" '{gate:$k,status:"SKIP",detail:"unknown gate kind in task header"}')" ;;
  esac

  if [ "$gate" != "none" ]; then
    printf '%s\n' "$g" > "$RES/$name.gate.json"
    gstatus="$(printf '%s' "$g" | jq -r '.status // "SKIP"' 2>/dev/null || echo SKIP)"
    case "$gstatus" in
      PASS) pass=$((pass+1)) ;;
      FAIL) fail=$((fail+1)) ;;
      *)    skip=$((skip+1)) ;;
    esac
  fi

  echo "| $name | $role | ok | $conformance | $gstatus | $toks | $wall |" >> "$SCORE"
  echo "    conformance=$conformance gate=$gstatus (${toks} tok/s, ${wall}s)"
done

{
  echo
  echo "**Gated:** $pass PASS · $fail FAIL · $skip SKIP (skips = missing tools, NOT successes)"
  echo "**Ungated (orchestrator judgment needed):** $nogate · **Transport errors:** $terr · **Total tasks:** $total"
  echo
  echo "Reading this: each task ran ONCE — this measures first-attempt gate pass-rate."
  echo "A class that fails here repeatedly (and keeps bouncing in real journaled use) is"
  echo "above this tier's ceiling — reroute it (policy/orchestrator.md), don't retry harder."
} >> "$SCORE"

echo
echo "Scorecard: $SCORE"
cat "$SCORE"
