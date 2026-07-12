#!/usr/bin/env bash
# airloom installer — pull the roster, render role Modelfiles, create roles, verify.
# Usage:
#   ./install.sh            pull FAST+CODER(+REVIEWER base), create roles, smoke-test
#   ./install.sh --with-heavy   also pull/create the 14B escalation tier
#   ./install.sh env        apply serve.env via launchctl and restart the Ollama app
# No account, no telemetry, no network beyond pulling model weights from ollama.com.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
HOST="${AIRLOOM_OLLAMA_HOST:-http://localhost:11434}"

say()  { printf '\033[1;36m[airloom]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[airloom]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[airloom]\033[0m %s\n' "$*" >&2; exit 1; }

command -v jq >/dev/null 2>&1 || die "jq not found — everything in airloom speaks JSON through it. Install: brew install jq"
command -v ollama >/dev/null 2>&1 || die "ollama not found. Install it first:
  - Download the macOS app from https://ollama.com/download (no account needed), or
  - brew install ollama
Then re-run this script."

# ---- subcommand: env -------------------------------------------------------
# serve.env keys are ALLOWLISTED before launchctl setenv. This is deliberate:
# launchctl writes the login-session environment for ALL GUI apps, so an
# arbitrary key (e.g. DYLD_INSERT_LIBRARIES, PATH) from a tampered serve.env
# would be a code-injection / hijack vector far beyond Ollama. Only known
# OLLAMA_* tuning knobs are applied; anything else is refused, loudly.
if [ "${1:-}" = "env" ]; then
  [ -f "$HERE/serve.env" ] || die "serve.env not found at $HERE/serve.env"
  say "Applying serve.env via launchctl setenv (allowlisted OLLAMA_* keys only)…"
  # shellcheck disable=SC2013
  while IFS='=' read -r k v; do
    case "$k" in ''|'#'*) continue ;; esac
    case "$k" in
      OLLAMA_FLASH_ATTENTION|OLLAMA_KV_CACHE_TYPE|OLLAMA_NUM_PARALLEL|\
      OLLAMA_MAX_LOADED_MODELS|OLLAMA_KEEP_ALIVE|OLLAMA_CONTEXT_LENGTH|OLLAMA_HOST) ;;
      *) warn "  refusing non-allowlisted key from serve.env: $k"; continue ;;
    esac
    launchctl setenv "$k" "$v"
    say "  $k=$v"
  done < <(grep -E '^[A-Z_]+=' "$HERE/serve.env")
  warn "Restart Ollama now (quit the menu-bar app and reopen, or restart 'ollama serve')."
  warn "launchctl setenv does not survive reboot — re-run './install.sh env' after restarts."
  warn "Note: keys you DELETE from serve.env stay set until logout; 'launchctl unsetenv <KEY>' clears one."
  exit 0
fi

WITH_HEAVY=0
case "${1:-}" in
  '') ;;
  --with-heavy) WITH_HEAVY=1 ;;
  *) die "unknown argument: $1 (usage: install.sh [--with-heavy | env])" ;;
esac

# ---- load roster (PARSED, never sourced) -----------------------------------
# models.conf is data the docs invite you to hand-edit, so we do NOT `source`
# it (that would execute any shell hidden in a value — a config-only PR would
# be RCE-on-install). We extract KEY="value" textually and validate every tag
# against the ollama tag charset, which excludes every shell metacharacter and
# the sed delimiters that could otherwise turn `sed s|__BASE__|$tag|` into a
# file-overwrite primitive.
[ -f "$HERE/models.conf" ] || die "models.conf not found at $HERE/models.conf"
get_conf() {  # $1=KEY -> value with surrounding quotes and trailing comment stripped
  grep -E "^$1=" "$HERE/models.conf" | head -1 \
    | sed -e "s/^$1=//" -e 's/[[:space:]]*#.*$//' -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'\$//" \
          -e 's/[[:space:]]*$//'
}
valid_tag() { case "$1" in ''|*[!A-Za-z0-9._:/@-]*) return 1 ;; *) return 0 ;; esac; }
require_tag() {  # $1=role-name $2=value
  valid_tag "$2" || die "models.conf $1 is not a valid ollama tag: '$2'
  (allowed: letters, digits, and . _ - : / @ — no shell metacharacters)"
}

FAST="$(get_conf FAST)";       require_tag FAST "$FAST"
CODER="$(get_conf CODER)";     require_tag CODER "$CODER"
REVIEWER="$(get_conf REVIEWER)"; require_tag REVIEWER "$REVIEWER"
HEAVY="$(get_conf HEAVY)"
[ -n "$FAST" ] && [ -n "$CODER" ] && [ -n "$REVIEWER" ] || die "models.conf must define FAST, CODER, REVIEWER"
if [ "$WITH_HEAVY" = "1" ]; then
  [ -n "$HEAVY" ] || die "--with-heavy given but models.conf defines no HEAVY"
  require_tag HEAVY "$HEAVY"
fi

# ---- pull distinct base tags -----------------------------------------------
PULL_LIST="$FAST
$CODER
$REVIEWER"
[ "$WITH_HEAVY" = "1" ] && PULL_LIST="$PULL_LIST
$HEAVY"

say "Pulling base models (distinct tags only)…"
printf '%s\n' "$PULL_LIST" | sort -u | while read -r tag; do
  [ -n "$tag" ] || continue
  say "  ollama pull $tag"
  ollama pull "$tag"
done

# ---- render templates + create roles ---------------------------------------
mkdir -p "$HERE/rendered"
render_and_create() {  # $1=role  $2=base_tag
  role="$1"; base="$2"
  tpl="$HERE/templates/$role.Modelfile"
  out="$HERE/rendered/$role.Modelfile"
  [ -f "$tpl" ] || die "missing template: $tpl"
  sed "s|__BASE__|$base|" "$tpl" > "$out"
  say "  ollama create airloom-$role  (FROM $base)"
  ollama create "airloom-$role" -f "$out"
}

say "Creating role models…"
render_and_create fast     "$FAST"
render_and_create coder    "$CODER"
render_and_create reviewer "$REVIEWER"
[ "$WITH_HEAVY" = "1" ] && render_and_create heavy "$HEAVY"

# ---- verify ----------------------------------------------------------------
say "Verifying: server reachable + tiny generation through the coder role…"
curl -fsS "$HOST/api/tags" >/dev/null 2>&1 || {
  warn "Ollama server not reachable at $HOST — start the app (or 'ollama serve') and run:"
  warn "  ../bridge/ollama-task.sh health"
  exit 0
}
resp="$(curl -fsS --max-time 120 -X POST "$HOST/api/chat" -d '{
  "model": "airloom-coder", "stream": false,
  "messages": [{"role":"user","content":"Return exactly the JSON {\"ok\":true} and nothing else."}]
}')" || die "generation smoke-test failed — see server logs"
content="$(printf '%s' "$resp" | jq -r '.message.content // empty')"
ec="$(printf '%s' "$resp" | jq -r '.eval_count // 0')"
ed="$(printf '%s' "$resp" | jq -r '.eval_duration // 0')"
toks="n/a"
[ "$ed" -gt 0 ] 2>/dev/null && toks="$(printf '%s' "$resp" | jq -r '(.eval_count / (.eval_duration/1e9)) | floor')"
say "Smoke test output: $content  (${toks} tok/s)"
say "Done. Next: './install.sh env' to apply server tuning, then try:"
say "  echo 'Write a C# extension method IsNullOrWhiteSpace-safe Truncate(this string, int max).' | ../bridge/ollama-task.sh run --role coder --brief -"
