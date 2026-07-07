#!/usr/bin/env bash
# airloom PreToolUse guard — structural safety, not behavioral (policy/rigor.md §9).
# Deliberately MINIMAL and PRECISE: blocks recursive force-deletes aimed at the
# ROOTS (/, the home directory itself, .git) in any flag spelling, while letting
# subpaths through — rm -rf /tmp/x and rm -rf ~/scratch are legitimate work.
# A guard that over-blocks gets disabled; a disabled guard protects nothing.
# Exit 2 blocks the call; stderr is fed back to the model as the reason.
set -uo pipefail
command -v jq >/dev/null 2>&1 || exit 0   # fail open: never brick the session

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
[ -n "$cmd" ] || exit 0

deny() { echo "airloom guard blocked this: $1 — if genuinely intended, the human runs it by hand." >&2; exit 2; }

# rm is dangerous only when BOTH recursive and force appear (any spelling:
# -rf, -fr, -r -f, --recursive --force) AND a target is a bare root:
# / , /* , ~ , ~/ , $HOME , or .git — terminated, so .gitignore etc. pass.
RM='(^|[;&|][[:space:]]*|sudo[[:space:]]+)rm[[:space:]]'
if printf '%s' "$cmd" | grep -qE "$RM"; then
  if printf '%s' "$cmd" | grep -qE "${RM}[^;&|]*(-[a-zA-Z]*r|--recursive)" \
  && printf '%s' "$cmd" | grep -qE "${RM}[^;&|]*(-[a-zA-Z]*f|--force)"; then
    TGT="(/|/\\*|~|~/|\\\$HOME/?|\"\\\$HOME\"|'\\\$HOME')([[:space:]]|$|[;&|'\"])"
    GIT="(\\.git/?)([[:space:]]|$|[;&|'\"])"
    if printf '%s' "$cmd" | grep -qE "${RM}[^;&|]*[[:space:]]${TGT}" \
    || printf '%s' "$cmd" | grep -qE "${RM}[^;&|]*[[:space:]]${GIT}"; then
      deny "recursive force-delete aimed at /, the home directory itself, or .git"
    fi
  fi
fi

if printf '%s' "$cmd" | grep -qE 'git push[^|;&]*( --force| -f)([^-a-z]|$)'; then
  if printf '%s' "$cmd" | grep -qE '(^|[ /:])(main|master)([ "'"'"']|$)'; then
    deny "force-push that appears to target main/master"
  fi
fi

exit 0
