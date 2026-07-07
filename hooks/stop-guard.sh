#!/usr/bin/env bash
# airloom Stop guard — mechanical "no silent stops" (policy/rigor.md §4).
# OPT-IN: only active when AIRLOOM_STRICT=1, because a stop-blocking hook that
# misfires is worse than the disease. Fails OPEN on every parse uncertainty.
# When active: a work turn may not end without an explicit terminal state.
set -uo pipefail
[ "${AIRLOOM_STRICT:-0}" = "1" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

input="$(cat)"

# Never fight our own block: if this stop already came from a stop hook, let it be.
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = "true" ] && exit 0

tp="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -n "$tp" ] && [ -f "$tp" ] || exit 0

# Last assistant text in the transcript; any parse trouble = allow the stop.
last="$(jq -rs '
  [ .[] | select(.type=="assistant") ] | last
  | .message.content
  | if type=="array" then (map(select(.type=="text") | .text) | join(" ")) else tostring end
' "$tp" 2>/dev/null | tail -c 3000)" || exit 0
# jq renders a missing assistant entry as the literal string "null" — that is
# parse uncertainty, and the contract is fail OPEN.
[ -n "$last" ] && [ "$last" != "null" ] || exit 0

# Terminal-state markers (generous on purpose — this is a floor, not a style guide).
if printf '%s' "$last" | grep -qEi '(DONE|COMPLETE|FINISHED|BLOCKED|FAILED|ABANDONED|IN FLIGHT|NO CHANGES? (WERE )?(MADE|NEEDED)|NOTHING TO DO|ANSWER[: ])'; then
  exit 0
fi

jq -n '{decision: "block",
        reason: "airloom strict mode: end the turn with an explicit state — what is DONE (with evidence), what is BLOCKED/FAILED (with the error), or state that no work was needed. Do not trail off."}'
exit 0
