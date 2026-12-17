#!/usr/bin/env bash
# SessionStart hook for Claude Code and Codex: puts the worktree's .status/STATUS.md into the session's
# context at startup, resume, /clear and after compaction.
# Falls back to .handoff/handoff.md, the old name, until in-flight worktrees move over.
set -euo pipefail

input=$(cat)
cwd=$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null) || exit 0
[[ -n "$cwd" ]] || exit 0
root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || exit 0
file="$root/.status/STATUS.md"
legacy=""
if [[ ! -s "$file" && -s "$root/.handoff/handoff.md" ]]; then
  file="$root/.handoff/handoff.md"
  legacy=1
fi
[[ -s "$file" ]] || exit 0

# SessionStart has no event ID. The transcript grows between compactions and resumes.
event=$(jq -r 'select(.session_id and .source) | .session_id + "-" + .source' <<<"$input")
transcript=$(jq -r '.transcript_path // empty' <<<"$input")
if [[ "$event" == *-startup ]]; then
  bash "$(dirname "$0")/once.sh" status-loader "$event" || exit 0
elif [[ -n "$event" && -f "$transcript" && -r "$transcript" ]]; then
  bash "$(dirname "$0")/once.sh" status-loader "$event-$(wc -c <"$transcript")" || exit 0
fi

lines=$(wc -l <"$file")
bytes=$(wc -c <"$file")
written=$(date -r "$file" '+%Y-%m-%d %H:%M %Z')
{
  echo "Status file for this worktree, from $file (last written $written)."
  echo "Read ~/dotfiles/agents/status.md and follow it."
  if [[ -n "$legacy" ]]; then
    echo "This is the old path. Move the directory to $root/.status/ and rename the file to STATUS.md the next time you rewrite it."
  fi
  # Claude Code replaces large hook output with a 2 KB preview, so a big file gets named
  # here instead of inlined.
  if ((bytes > 8000)); then
    echo "It is $lines lines ($((bytes / 1024)) KB), too big to load here."
    echo "Read it, then rewrite it down to the current state before you continue."
  else
    echo
    cat "$file"
  fi
} | jq -Rs '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: .}}'
