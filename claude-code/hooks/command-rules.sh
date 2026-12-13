#!/usr/bin/env bash
# PreToolUse/Bash hook: the first time in a session that a command matches an
# event rule's `condition`, block it and show the rules, so the retry follows them.
# The rules are OMP's rule files (omp/rules/*.md), which OMP fires natively.
#
# Registered for SessionStart (compact) too: compaction drops the rules from
# context, so it clears the session's markers and they show again.
#
# stdin: hook JSON. stdout: deny verdict, or nothing when no rule is new.

set -uo pipefail

input=$(cat)
session=$(jq -r '.session_id // "none"' <<<"$input" 2>/dev/null) || exit 0
markers="${TMPDIR:-/tmp}/claude-command-rules/$session"
if [ "$(jq -r '.hook_event_name // ""' <<<"$input")" = SessionStart ]; then
  rm -rf "$markers"
  exit 0
fi
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
[ -n "$cmd" ] || exit 0
# Subagents share the session id; each agent gets its own markers.
seen="$markers/$(jq -r '.agent_id // "main"' <<<"$input")"
reason=""

for rule in "$HOME"/.config/omp/rules/*.md; do
  name=$(basename "$rule" .md)
  [ -e "$seen/$name" ] && continue
  cond=$(sed -n "s/^condition: '\(.*\)'\$/\1/p" "$rule")
  [ -n "$cond" ] || continue
  CMD="$cmd" COND="$cond" perl -e 'exit($ENV{CMD} =~ /$ENV{COND}/ ? 0 : 1)' || continue
  mkdir -p "$seen" && touch "$seen/$name"
  reason+="
## Rule $name

$(awk 'n >= 2; /^---$/ { n++ }' "$rule")
"
done

[ -n "$reason" ] || exit 0
jq -n --arg reason "These rules apply to this command. Follow them, then run the command again.
$reason" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $reason}}'
