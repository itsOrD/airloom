#!/usr/bin/env bash
# airloom PreToolUse guard — structural safety, not behavioral (policy/rigor.md §9).
# Deliberately MINIMAL: only catastrophic, hard-to-reverse patterns. A nanny hook
# you end up disabling protects nothing; a narrow one you keep protects something.
# Exit 2 blocks the call; stderr is fed back to the model as the reason.
set -uo pipefail
command -v jq >/dev/null 2>&1 || exit 0   # fail open: never brick the session

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
[ -n "$cmd" ] || exit 0

deny() { echo "airloom guard blocked this: $1 — if genuinely intended, the human runs it by hand." >&2; exit 2; }

case "$cmd" in
  *'rm -rf /'*|*'rm -rf ~'*|*'rm -rf "$HOME"'*|*'rm -rf $HOME'*)
    deny "recursive delete aimed at / or the home directory" ;;
  *'rm -rf .git'*)
    deny "deleting the git history" ;;
esac

if printf '%s' "$cmd" | grep -qE 'git push[^|;&]*( --force| -f)([^-a-z]|$)'; then
  if printf '%s' "$cmd" | grep -qE '(^|[ /:])(main|master)([ "'"'"']|$)'; then
    deny "force-push that appears to target main/master"
  fi
fi

exit 0
