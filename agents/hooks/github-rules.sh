#!/usr/bin/env bash
# PreToolUse hook for Claude Code and Codex.
# Blocks the first GitHub write in each session until the agent has read
# agents/github.md. Later calls in the same session pass through.
set -euo pipefail

rules="$HOME/dotfiles/agents/github.md"
input=$(cat)

tool="" sid="" cmd=""
parsed=$(jq -r '@sh "tool=\(.tool_name // "") sid=\(.session_id // "") cmd=\(.tool_input.command // "")"' <<<"$input" 2>/dev/null) || exit 0
eval "$parsed"
[[ -n "$sid" ]] || exit 0

is_github_write=false
if [[ "$tool" =~ [Gg]it[Hh]ub && "$tool" =~ (write|create|update|comment|review|merge) ]]; then
  is_github_write=true
elif [[ "$tool" == "Bash" ]]; then
  if grep -qE '(^|[;&|(]|[[:space:]])(gh[[:space:]]+(pr|issue)[[:space:]]+(create|edit|comment|review|merge|close|reopen)|gh[[:space:]]+api([^[:alnum:]_]|$).*(-X[[:space:]]*(POST|PATCH|PUT|DELETE)|--method|[[:space:]]-[fF][[:space:]]|--(raw-)?field|--input))' <<<"$cmd"; then
    is_github_write=true
  fi
fi
[[ "$is_github_write" == true ]] || exit 0

marker_dir="${TMPDIR:-/tmp}/agent-github-rules"
mkdir -p "$marker_dir"
marker="$marker_dir/${sid//[^A-Za-z0-9_-]/_}"
[[ -e "$marker" ]] && exit 0
touch "$marker"

jq -n --arg reason "Before this GitHub write, read $rules and apply it to what you are about to publish, then retry the call." '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: $reason
  }
}'
