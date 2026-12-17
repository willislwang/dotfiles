#!/usr/bin/env bash
# PreToolUse hook for Claude Code and Codex on the Google Docs write tools.
# Reminds the agent to humanize the prose before it writes it to the doc.
set -euo pipefail

cat >/dev/null
jq -n '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    additionalContext: "Reminder: run the humanizer:humanize pass on the doc prose before finalizing - cut AI slop, keep technical claims and code references, keep a neutral voice for formal docs."
  }
}'
