#!/usr/bin/env bash
# airloom PreToolUse guard — structural safety, not behavioral (policy/rigor.md §9).
# Deliberately MINIMAL and PRECISE: blocks recursive force-deletes aimed at the
# ROOTS (/, the home directory itself, .git) in any flag spelling, while letting
# subpaths through — rm -rf /tmp/x and rm -rf ~/scratch are legitimate work.
# A guard that over-blocks gets disabled; a disabled guard protects nothing.
# Exit 2 blocks the call; stderr is fed back to the model as the reason.
set -uo pipefail
# Fail open (never brick the session), but say so on stderr — a silently
# disabled guard is worse than a noisy one. If jq vanishes (brew upgrade, PATH
# edit), this line is your only clue the rm/force-push guard is off.
command -v jq >/dev/null 2>&1 || { echo "airloom guard: jq missing — guard DISABLED for this call" >&2; exit 0; }

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
[ -n "$cmd" ] || exit 0

deny() { echo "airloom guard blocked this: $1 — if genuinely intended, the human runs it by hand." >&2; exit 2; }

# rm is dangerous only when BOTH recursive and force appear (any spelling:
# -rf, -fr, -r -f, --recursive --force) AND a target is a bare root: / // /. /*
# ~ ~/ ~/. $HOME ${HOME} (optionally quoted, optionally /.) or .git — all
# terminated, so /tmp/x, ~/scratch, .gitignore pass.
# Honest scope: this is defense-in-depth against a model's *accidental*
# catastrophes, not a security boundary — a determined obfuscation (variables,
# xargs, find -delete) evades any regex. The real protections are harness
# permissions and branch/worktree isolation (policy/rigor.md §9).
RM='(^|[;&|][[:space:]]*|sudo[[:space:]]+)rm[[:space:]]'
if printf '%s' "$cmd" | grep -qE "$RM"; then
  # flag tokens must start at a word boundary (right after "rm " or a later
  # space) so the 'r' inside '--force' can't satisfy the recursive check
  if printf '%s' "$cmd" | grep -qE "${RM}([^;&|]*[[:space:]])?(-[a-zA-Z]*r|--recursive([[:space:]]|$))" \
  && printf '%s' "$cmd" | grep -qE "${RM}([^;&|]*[[:space:]])?(-[a-zA-Z]*f|--force([[:space:]]|$))"; then
    TGT="[\"']?(/+\\.?|/\\*|(~|\\\$HOME|\\\$\\{HOME\\})(/\\.?)?)([[:space:]]|$|[;&|'\"])"
    GIT="[\"']?(\\./)?\\.git(/\\.?)?([[:space:]]|$|[;&|'\"])"
    if printf '%s' "$cmd" | grep -qE "${RM}[^;&|]*[[:space:]]${TGT}" \
    || printf '%s' "$cmd" | grep -qE "${RM}[^;&|]*[[:space:]]${GIT}"; then
      deny "recursive force-delete aimed at /, the home directory itself, or .git"
    fi
  fi
fi

# --force-with-lease is deliberately allowed: it refuses to clobber unseen
# remote work, which is the failure mode this guard exists to prevent.
if printf '%s' "$cmd" | grep -qE 'git push[^|;&]*( --force| -f)([^-a-z]|$)'; then
  if printf '%s' "$cmd" | grep -qE '(^|[ /:])(main|master)([ "'"'"']|$)'; then
    deny "force-push that appears to target main/master"
  fi
fi

exit 0
