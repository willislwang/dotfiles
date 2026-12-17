#!/usr/bin/env bash
# Codex can dispatch one event through both its session and project configs.
# Claim it with a single exclusive create in the existing temp directory.
set -euo pipefail

kind=$1
event=$2
[[ -n "$event" ]] || exit 0
marker="${TMPDIR:-/tmp}/agent-$UID-$kind-${event//[^A-Za-z0-9_-]/_}"
if (set -C; : >"$marker") 2>/dev/null; then
  exit 0
fi
# Keep the reminder if the temp directory is unwritable.
[[ ! -e "$marker" ]]
