#!/usr/bin/env bash
# airloom bridge — hand ONE leaf task to a local Ollama worker; get back a
# transport envelope (JSON, stdout) the orchestrator can trust mechanically.
#
#   ollama-task.sh health
#   ollama-task.sh preflight
#   ollama-task.sh run --role <fast|coder|reviewer|heavy> --brief <file|-> \
#       [--task-id slug] [--ctx N] [--temp T] [--timeout SECS] [--contract]
#
# Envelope (always emitted on stdout, even on failure):
# {
#   "task_id":     "...",
#   "role":        "coder",
#   "model":       "airloom-coder",
#   "transport":   "ok | error | preflight_refused",
#   "conformance": "contract | wrapped | violated | n/a",
#   "contract":    { worker's contract JSON (policy/contract.md) } | null,
#   "raw_output":  "worker's raw text, always preserved",
#   "error":       "transport/preflight detail when relevant",
#   "metrics":     { "wall_s": n, "tok_s": n, "eval_count": n, "prompt_tokens": n }
# }
# Exit codes: 0 transport ok · 2 preflight refused · 3 transport error · 64 usage
#             (health exits 1 when the server is unreachable)
# Brief and worker output of any size are safe — large text is staged in temp
# files, never passed as shell arguments (no ARG_MAX ceiling).
#
# Design notes (policy/rigor.md):
#   §1  the envelope reports what HAPPENED, never what the worker claims
#   §4  no silent stops — every path emits a complete envelope
#   §10 malformed contract JSON is caught HERE, zero orchestrator tokens spent
set -uo pipefail

HOST="${AIRLOOM_OLLAMA_HOST:-http://localhost:11434}"
MIN_FREE_PCT="${AIRLOOM_MIN_FREE_PCT:-30}"

# Help goes to stderr (stdout is reserved for the JSON envelope) and shows the
# full synopsis + envelope + exit-code contract, not a truncated head.
usage() { sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 64; }
command -v jq >/dev/null 2>&1 || { echo "ollama-task.sh requires jq (brew install jq)" >&2; exit 64; }

# macOS memory state, verified against XNU source (kern_memorystatus_notify.c):
# kern.memorystatus_vm_pressure_level returns dispatch-style 1=normal / 2=warn /
# 4=critical; kern.memorystatus_level is the system-wide free percentage
# (includes purgeable — tracks real pressure better than raw free RAM).
# Non-macOS or missing sysctls: fall back to permissive values, loudly.
pressure_level() {
  p="$(sysctl -n kern.memorystatus_vm_pressure_level 2>/dev/null)"
  [ -n "$p" ] || { echo "warn: pressure sysctl unavailable; assuming normal" >&2; p=1; }
  printf '%s' "$p"
}
free_pct() {
  p="$(sysctl -n kern.memorystatus_level 2>/dev/null)"
  if [ -z "$p" ]; then
    p="$(memory_pressure 2>/dev/null | awk -F': ' '/memory free percentage/ {gsub(/[% ]/,"",$2); print $2; exit}')"
  fi
  if [ -z "$p" ]; then echo "warn: no free-memory source; skipping RAM check" >&2; p=100; fi
  printf '%s' "$p"
}

ollama_up() { curl -fsS --max-time 5 "$HOST/api/tags" >/dev/null 2>&1; }

# emit reads its two potentially-large fields (contract, raw_output) from FILES
# via --slurpfile / --rawfile so worker output of any size can never blow
# ARG_MAX and swallow the envelope. Callers pass file paths; $CJ_NULL and
# $RAW_EMPTY are pre-made stand-ins for "no contract" / "no raw output".
emit() {  # $1 task_id $2 role $3 model $4 transport $5 conformance
          # $6 contract_file (JSON obj, or a file containing `null`)
          # $7 raw_file (text) $8 error $9 wall_s $10 tok_s $11 eval_count $12 prompt_tokens
  jq -n \
    --arg task_id "$1" --arg role "$2" --arg model "$3" \
    --arg transport "$4" --arg conformance "$5" \
    --slurpfile _c "$6" \
    --rawfile raw "$7" --arg error "$8" \
    --argjson wall "${9:-0}" --argjson toks "${10:-0}" \
    --argjson evc "${11:-0}" --argjson ptk "${12:-0}" \
    '{task_id:$task_id, role:$role, model:$model, transport:$transport,
      conformance:$conformance, contract:($_c[0] // null), raw_output:$raw, error:$error,
      metrics:{wall_s:$wall, tok_s:$toks, eval_count:$evc, prompt_tokens:$ptk}}'
}

cmd="${1:-}"; shift 2>/dev/null || true
case "$cmd" in

health)
  if ollama_up; then
    echo "ollama: up at $HOST"
    curl -fsS "$HOST/api/tags" | jq -r '.models[].name' | sed 's/^/  /'
    echo "airloom roles present: $(curl -fsS "$HOST/api/tags" | jq -r '[.models[].name | select(startswith("airloom-"))] | length')"
  else
    echo "ollama: NOT reachable at $HOST (start the app or 'ollama serve')" >&2; exit 1
  fi ;;

preflight)
  p="$(free_pct)"; lvl="$(pressure_level)"; up=false; ollama_up && up=true
  ok=true; reason=""
  [ "$up" = "false" ] && { ok=false; reason="ollama unreachable at $HOST"; }
  if [ "$lvl" != "1" ]; then
    ok=false; reason="${reason:+$reason; }memory pressure level $lvl (1=normal 2=warn 4=critical) — macOS is already compressing/swapping; do not load a model now."
  fi
  if [ "$p" -lt "$MIN_FREE_PCT" ] 2>/dev/null; then
    ok=false; reason="${reason:+$reason; }memory free ${p}% < ${MIN_FREE_PCT}% floor — a model load now risks a swap-storm (Teams will feel it). Close apps or route this task to a hosted tier."
  fi
  jq -n --argjson ok "$ok" --arg free_pct "$p" --arg lvl "$lvl" --argjson ollama "$up" --arg reason "$reason" \
    '{ok:$ok, free_pct:($free_pct|tonumber? // 100), pressure_level:($lvl|tonumber? // 1), ollama:$ollama, reason:$reason}'
  [ "$ok" = "true" ] || exit 2 ;;

run)
  role="" brief_src="" task_id="task" ctx="" temp="" timeout=600 contract=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --role) role="${2:?}"; shift 2 ;;
      --brief) brief_src="${2:?}"; shift 2 ;;
      --task-id) task_id="${2:?}"; shift 2 ;;
      --ctx) ctx="${2:?}"; case "$ctx" in ''|*[!0-9]*) echo "--ctx must be an integer" >&2; usage ;; esac; shift 2 ;;
      --temp) temp="${2:?}"; case "$temp" in ''|.|*[!0-9.]*|*.*.*) echo "--temp must be numeric (e.g. 0.2)" >&2; usage ;; esac; shift 2 ;;
      --timeout) timeout="${2:?}"; case "$timeout" in ''|*[!0-9]*) echo "--timeout must be an integer" >&2; usage ;; esac; shift 2 ;;
      --contract) contract=1; shift ;;
      *) usage ;;
    esac
  done
  [ -n "$role" ] && [ -n "$brief_src" ] || usage
  model="airloom-$role"

  # Scratch dir: staging for large text (ARG_MAX-proof) + emit's file inputs.
  SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/airloom-task.XXXXXX")" || { echo "cannot create temp dir" >&2; exit 3; }
  trap 'rm -rf "$SCRATCH"' EXIT
  CJ_NULL="$SCRATCH/null"; printf 'null' > "$CJ_NULL"       # "no contract" for emit
  RAW_EMPTY="$SCRATCH/empty"; : > "$RAW_EMPTY"              # "no raw output" for emit
  brief_f="$SCRATCH/brief"; content_f="$SCRATCH/content"; contract_f="$SCRATCH/contract"

  if [ "$brief_src" = "-" ]; then
    [ -t 0 ] && echo "reading brief from terminal stdin — end with Ctrl-D" >&2
    cat > "$brief_f"
  else
    [ -f "$brief_src" ] || { emit "$task_id" "$role" "$model" error n/a "$CJ_NULL" "$RAW_EMPTY" "brief file not found: $brief_src" 0 0 0 0; exit 3; }
    cat "$brief_src" > "$brief_f"
  fi

  # An empty/whitespace-only brief would load a multi-GB model to produce junk —
  # the one thing this fanless machine can't afford. Refuse before dispatch.
  case "$(tr -d '[:space:]' < "$brief_f")" in
    '') emit "$task_id" "$role" "$model" error n/a "$CJ_NULL" "$RAW_EMPTY" "brief is empty or whitespace-only: $brief_src" 0 0 0 0; exit 3 ;;
  esac

  # Contract mode: append the return-format demand (roles keep their baked
  # SYSTEM prompt; the contract is per-dispatch, not per-role).
  if [ "$contract" = "1" ]; then
    printf '\n\nReturn ONLY a JSON object, no code fences, with exactly these fields:\n{"task_id":"%s","status":"DONE|BLOCKED|FAILED","output":"the artifact","self_check":"what you did to check","assumptions":[],"not_verified":[],"not_done":[],"blocked_reason":"required unless DONE"}\n' "$task_id" >> "$brief_f"
  fi

  # Pre-flight (policy/orchestrator.md hardware standing orders).
  if [ "${AIRLOOM_SKIP_PREFLIGHT:-0}" != "1" ]; then
    pf="$("$0" preflight)" || {
      emit "$task_id" "$role" "$model" preflight_refused n/a "$CJ_NULL" "$RAW_EMPTY" \
        "$(printf '%s' "$pf" | jq -r '.reason // "preflight failed"')" 0 0 0 0
      exit 2
    }
  fi

  opts='{}'
  [ -n "$ctx" ]  && opts="$(jq -n --argjson o "$opts" --argjson v "$ctx"  '$o + {num_ctx:$v}')"
  [ -n "$temp" ] && opts="$(jq -n --argjson o "$opts" --argjson v "$temp" '$o + {temperature:$v}')"

  # --rawfile keeps the (possibly huge) brief off the argv list.
  payload="$SCRATCH/payload"
  jq -n --arg m "$model" --rawfile b "$brief_f" --argjson o "$opts" \
    '{model:$m, stream:false, options:$o, messages:[{role:"user",content:$b}]}' > "$payload"

  t0=$(date +%s)
  resp="$(curl -fsS --max-time "$timeout" -X POST "$HOST/api/chat" --data-binary @"$payload" 2>&1)"
  rc=$?
  t1=$(date +%s); wall=$((t1 - t0))

  if [ $rc -ne 0 ]; then
    emit "$task_id" "$role" "$model" error n/a "$CJ_NULL" "$RAW_EMPTY" \
      "curl failed (rc=$rc, ${wall}s — timeout, model missing, or server down): $(printf '%s' "$resp" | head -c 300)" \
      "$wall" 0 0 0
    exit 3
  fi

  printf '%s' "$resp" | jq -r '.message.content // empty' > "$content_f"
  evc="$(printf '%s' "$resp" | jq -r '.eval_count // 0')"
  ptk="$(printf '%s' "$resp" | jq -r '.prompt_eval_count // 0')"
  toks="$(printf '%s' "$resp" | jq -r 'if (.eval_duration // 0) > 0 then ((.eval_count / (.eval_duration/1e9))*10 | floor)/10 else 0 end')"

  conformance="n/a"; contract_out="$CJ_NULL"
  if [ "$contract" = "1" ]; then
    # Strip code fences, then require EXACTLY ONE JSON object. A model that
    # repeats its contract (a classic small-model loop) emits a multi-object
    # stream → not clean → conformance=wrapped, raw preserved (never crashes emit).
    parsed_f="$SCRATCH/parsed"
    if sed -e 's/^```[a-zA-Z]*$//' -e 's/^```$//' "$content_f" \
       | jq -ce -s 'if length==1 and (.[0]|type=="object") then .[0] else empty end' > "$parsed_f" 2>/dev/null \
       && [ -s "$parsed_f" ]; then
      status="$(jq -r '.status // empty' "$parsed_f")"
      out_len="$(jq -r '.output // "" | length' "$parsed_f")"
      case "$status" in
        DONE)   [ "$out_len" = "0" ] && conformance="violated" || conformance="contract" ;;  # DONE needs an artifact
        BLOCKED|FAILED) conformance="contract" ;;
        *) conformance="violated" ;;                              # missing/illegal status
      esac
      contract_out="$parsed_f"
    else
      conformance="wrapped"   # not clean single-object JSON; raw preserved below
    fi
  fi

  emit "$task_id" "$role" "$model" ok "$conformance" "$contract_out" "$content_f" "" \
    "$wall" "$toks" "$evc" "$ptk" ;;

*) usage ;;
esac
