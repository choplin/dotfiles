#!/bin/sh
# Codex SessionStart hook: tell Rex how to resume this Codex session.
#
# Rex ships a trust rule for `codex resume <uuid>`, but Codex does not report
# its session. This hook sends the report (OSC 7577) on behalf of Codex.
# Spec: https://www.superlogical.com/rex/docs/build/program-resume
#
# The hook must never disturb Codex, so every unmet precondition exits 0
# without output.

set -u

[ -n "${OSC7577_TOKEN:-}" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

# Sessions without a transcript are not persisted and cannot be resumed.
session_id=$(jq -r 'select(.transcript_path // "" | length > 0) | .session_id // empty' 2>/dev/null)
printf '%s\n' "$session_id" |
  grep -Eqx '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}' || exit 0

# Find the nearest Codex ancestor. It owns the record.
pid=$PPID
while :; do
  case "$pid" in '' | 0 | 1) exit 0 ;; esac
  exe=$(ps -o comm= -p "$pid") || exit 0
  case "${exe##*/}" in codex | .codex-wrapped) break ;; esac
  pid=$(ps -o ppid= -p "$pid" | tr -d ' ')
done

# Only the interactive TUI can be resumed in a terminal.
case " $(ps -o args= -p "$pid") " in
  *' exec '* | *' review '* | *' app-server '* | *' mcp-server '*) exit 0 ;;
esac

# Hooks may run without a controlling terminal, so write to the owner's.
tty=$(ps -o tty= -p "$pid" | tr -d ' ')
case "$tty" in '' | '?'*) exit 0 ;; esac
[ -w "/dev/$tty" ] || exit 0

b64() { printf '%s' "$1" | base64 | tr -d '\n'; }

body="pid=$pid:time=$(date +%s):argv=$(b64 codex),$(b64 resume),$(b64 "$session_id")"
# printf is a shell builtin, which keeps the token out of the process list.
mac=$(printf '%s:%s' "$body" "$OSC7577_TOKEN" |
  { sha256sum 2>/dev/null || shasum -a 256; } | cut -c1-64)
printf '\033]7577;%s:mac=%s\033\\' "$body" "$mac" >"/dev/$tty"
exit 0
