#!/usr/bin/env bash
# Codex can dispatch the same event through both the session and project configs.
# mkdir lets one handler claim the event even if both start at the same time.
set -euo pipefail

kind=$1
event=$2
[[ -n "$event" ]] || exit 0
marker_dir="${TMPDIR:-/tmp}/agent-$kind"
marker="$marker_dir/${event//[^A-Za-z0-9_-]/_}"
mkdir -p "$marker_dir" || exit 0
if ! mkdir "$marker" 2>/dev/null && [[ -e "$marker" ]]; then
  exit 1
fi
