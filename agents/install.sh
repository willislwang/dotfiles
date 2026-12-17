#!/usr/bin/env bash
# Gives Claude Code and Codex the same setup from this repository:
# - registers the hooks in hooks/manifest.json with both agents,
# - links each skill in ~/.agents/skills into ~/.claude/skills, since Codex reads ~/.agents/skills itself,
# - shows skill descriptions in Codex's skill list.
# It prints each step left for the user, one per line, and nothing else.
# With --check it changes nothing and prints each difference from this setup instead.
set -Eeuo pipefail

AGENTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOKS_DIR="$AGENTS_DIR/hooks"
# The awk, jq and Python programs this script runs.
LIB="$AGENTS_DIR/lib"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CLAUDE_SETTINGS="$CLAUDE_DIR/settings.json"
CLAUDE_SKILLS="$CLAUDE_DIR/skills"
AGENT_SKILLS="$HOME/.agents/skills"
SKILL_LOCK="$HOME/.agents/.skill-lock.json"
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
CODEX_CONFIG="$CODEX_HOME/config.toml"
CODEX_HOOKS_JSON="$CODEX_HOME/hooks.json"
# Hooks that only one agent gets on purpose, each with the reason.
UNSHARED="$HOOKS_DIR/unshared.json"
# Each hook command this script registers starts with this prefix, which tells its hooks apart from others.
PREFIX="bash $HOOKS_DIR/"
# The field separator for the hook records below. read would collapse an empty field between two tabs.
SEP="$(printf '\037')"

check=false
case "${1:-}" in
  --check) check=true ;;
  "") ;;
  *) echo "usage: $0 [--check]" >&2; exit 2 ;;
esac
if [[ $# -gt 1 ]]; then echo "usage: $0 [--check]" >&2; exit 2; fi

tmp="$(mktemp -d)"
staged=""
trap 'rm -rf "$tmp"; if [[ -n "$staged" ]]; then rm -f "$staged"; fi' EXIT

# The manifest with each hook's full command: [{event, matcher, timeout, command}].
hooks="$(jq --arg prefix "$PREFIX" '[.[] | {event, matcher, timeout, command: ($prefix + .script)}]' "$HOOKS_DIR/manifest.json")"

say() {
  printf '%s\n' "$*"
}

# Replaces a config file with a new version, keeping the file's mode.
# In check mode it prints the problem instead.
apply() {
  local new="$1"
  local target="$2"
  local problem="$3"
  local original="$4"

  if [[ "$check" == true ]]; then
    say "$problem"
    return
  fi
  mkdir -p "$(dirname "$target")"
  if [[ -L "$target" ]]; then
    target="$(realpath "$target")"
  fi
  staged="$(mktemp "$target.tmp.XXXXXX")"
  if [[ -e "$target" ]]; then
    cp -p "$target" "$staged"
  fi
  cat "$new" >"$staged"
  if [[ -e "$target" ]] && ! cmp -s "$target" "$original"; then
    echo "$target changed during installation. Rerun the installer." >&2
    exit 1
  fi
  mv "$staged" "$target"
  staged=""
}

claude_hooks() {
  local current="$tmp/claude-current.json"
  local new="$tmp/claude-new.json"

  if [[ -f "$CLAUDE_SETTINGS" ]]; then
    cp "$CLAUDE_SETTINGS" "$current"
  else
    : >"$current"
  fi
  if jq -e '.disableAllHooks == true' "$current" >/dev/null; then
    say "Claude Code has disableAllHooks set in $CLAUDE_SETTINGS"
  fi
  # Unchanged hooks stay where they are, so a rerun leaves the file alone.
  jq -s --arg prefix "$PREFIX" --argjson wanted "$hooks" -L "$LIB" 'include "hooks";
    (if length > 1 then error("Multiple Claude settings objects") else .[0] // {} end) |
    .hooks = ((.hooks // {}) | with_entries(.key as $event | .value |= (
      reduce .[] as $g ([];
        if any($wanted[]; .event == $event and group == $g) then
          if any(.[]; . == $g) then . else . + [$g] end
        else . + [$g | without_ours($prefix)] end))))
    | reduce $wanted[] as $h (.;
        if any(.hooks[$h.event][]?; . == ($h | group)) then . else .hooks[$h.event] += [$h | group] end)
  ' "$current" >"$new"
  if ! jq -en --slurpfile a "$current" --slurpfile b "$new" '$a == $b' >/dev/null; then
    apply "$new" "$CLAUDE_SETTINGS" "The Claude Code hooks in $CLAUDE_SETTINGS differ from $HOOKS_DIR/manifest.json" "$current"
  fi
}

# Earlier versions of this setup registered hooks in Codex's hooks.json, which Isaac replaces on every launch.
codex_hooks_json() {
  local new="$tmp/codex-hooks.json"
  local current="$tmp/codex-hooks-original.json"

  [[ -s "$CODEX_HOOKS_JSON" ]] || return 0
  cp "$CODEX_HOOKS_JSON" "$current"
  jq --arg prefix "$PREFIX" -L "$LIB" 'include "hooks"; if any(.hooks[]?[]?.hooks[]?; ours($prefix)) then .hooks |= with_entries(.value |= map(without_ours($prefix))) else . end' \
    "$current" >"$new"
  if jq -en --slurpfile a "$current" --slurpfile b "$new" '$a == $b' >/dev/null; then
    return 0
  fi
  apply "$new" "$CODEX_HOOKS_JSON" "$CODEX_HOOKS_JSON registers dotfiles hooks, which belong in $CODEX_CONFIG" "$current"
}

# The dotfiles hooks as Codex config.toml tables, grouped by event in manifest order.
codex_hooks_toml() {
  jq -r 'group_by(.event)[][] |
    "[[hooks.\(.event)]]\nmatcher = \(.matcher | tojson)\n\n[[hooks.\(.event).hooks]]\ntype = \"command\"\ncommand = \(.command | tojson)\ntimeout = \(.timeout)\n"' <<<"$hooks"
}

# Our hook handlers without their group index, in a stable order, for comparing two configs.
normalize_hooks() {
  cut -d "$SEP" -f 1,3- "$1" | sort -s -t "$SEP" -k 1,1
}

# Writes the dotfiles hooks into [hooks] in Codex's config.toml, which Isaac leaves alone, and turns on
# skill descriptions.
codex_config() {
  local current="$tmp/codex-current.toml"
  local desired="$tmp/codex-desired.toml"
  local ours="$tmp/codex-ours.tsv"
  local wanted="$tmp/codex-wanted.tsv"
  local edited="$tmp/codex-edited.toml"
  local new="$tmp/codex-new.toml"
  local problems=()
  local problem
  local hooks_changed=no

  if [[ -f "$CODEX_CONFIG" ]]; then
    cp "$CODEX_CONFIG" "$current"
  else
    : >"$current"
  fi
  codex_hooks_toml >"$desired"
  : >"$ours"
  : >"$wanted"
  awk -v prefix="$PREFIX" -v sep="$SEP" -v ours_file="$ours" -f "$LIB/hook-tables.awk" "$current" >/dev/null
  awk -v prefix="$PREFIX" -v sep="$SEP" -v ours_file="$wanted" -f "$LIB/hook-tables.awk" "$desired" >/dev/null

  cp "$current" "$edited"
  if ! awk -f "$LIB/feature-is-set.awk" "$current"; then
    problems+=("Codex leaves skill descriptions out of its skill list: $CODEX_CONFIG does not set omit_skill_descriptions = false under [features]")
    awk -f "$LIB/set-feature.awk" "$current" >"$edited"
  fi
  if [[ "$(normalize_hooks "$ours")" != "$(normalize_hooks "$wanted")" ]]; then
    problems+=("The Codex hooks in $CODEX_CONFIG differ from $HOOKS_DIR/manifest.json")
    hooks_changed=yes
    {
      awk -v prefix="$PREFIX" -v sep="$SEP" -v ours_file=/dev/null -f "$LIB/hook-tables.awk" "$edited" | awk -f "$LIB/trim-end.awk"
      if [[ -s "$edited" ]]; then
        echo
      fi
      cat "$desired"
    } >"$new"
    mv "$new" "$edited"
  fi
  [[ ${#problems[@]} -gt 0 ]] || return 0

  if [[ "$check" == true ]]; then
    for problem in "${problems[@]}"; do
      say "$problem"
    done
    return
  fi
  if [[ -s "$current" ]]; then
    python3 -I "$LIB/verify-codex-config.py" "$current" "$edited" "$hooks" "$PREFIX" "$hooks_changed" >&2
  fi
  apply "$edited" "$CODEX_CONFIG" "" "$current"
}

# Prints each hook that one agent runs and the other lacks: a hook in Claude Code's settings.json or Codex's
# config.toml that is neither in the manifest nor listed in unshared.json. Codex's hooks.json is left out,
# because Isaac owns it and gives Claude Code the same hooks through its managed settings.
hooks_outside_manifest() {
  local others="$tmp/codex-others.tsv"
  local event hook_command

  if [[ -s "$CLAUDE_SETTINGS" ]]; then
    jq -r --arg prefix "$PREFIX" --slurpfile unshared "$UNSHARED" '
      [$unshared[0][] | select(.agent == "claude") | .command_prefix] as $skip
      | (.hooks // {}) | to_entries[] | .key as $event | .value[] | .hooks[]?
      | (.command // "a \(.type) hook") as $command
      | select(($command | startswith($prefix)) or any($skip[]; . as $p | $command | startswith($p)) | not)
      | "Claude Code has a \($event) hook that Codex lacks: \($command | .[0:120])"
    ' "$CLAUDE_SETTINGS"
  fi
  [[ -f "$CODEX_CONFIG" ]] || return 0
  : >"$others"
  awk -v prefix="$PREFIX" -v sep="$SEP" -v ours_file=/dev/null -v others_file="$others" \
    -f "$LIB/hook-tables.awk" "$CODEX_CONFIG" >/dev/null
  while IFS="$SEP" read -r event _ _ _ hook_command _; do
    hook_command="$(jq -r . <<<"${hook_command:-null}")"
    if ! jq -e --arg command "$hook_command" \
      'any(.[] | select(.agent == "codex") | .command_prefix; . as $p | $command | startswith($p))' \
      "$UNSHARED" >/dev/null; then
      say "Codex has a $event hook in $CODEX_CONFIG that Claude Code lacks: ${hook_command:0:120}"
    fi
  done <"$others"
}

# Prints what keeps one personal skill from loading the same way in Claude Code and Codex.
skill_problems() {
  local dir="$1"
  local name="$2"
  local output

  output="$(awk -v file="$dir/SKILL.md" -v dir_name="$name" -v q="'" -f "$LIB/skill-frontmatter.awk" "$dir/SKILL.md")"
  if [[ "$output" == *EXPLICIT_ONLY* ]]; then
    output="${output%EXPLICIT_ONLY}"
    if ! grep -Eqs '^[[:space:]]*allow_implicit_invocation:[[:space:]]*false' "$dir/agents/openai.yaml"; then
      output="${output}$dir sets disable-model-invocation, but Codex ignores it; add agents/openai.yaml with policy.allow_implicit_invocation: false"
    fi
  fi
  if [[ -n "${output//[[:space:]]/}" ]]; then
    say "$output"
  fi
}

resolve_dir() {
  (cd -P "$1" 2>/dev/null && pwd -P) || true
}

# Codex reads ~/.agents/skills itself; Claude Code needs a link in ~/.claude/skills.
skills() {
  local upstream=""
  local skill name link

  [[ -d "$AGENT_SKILLS" ]] || return 0
  if [[ -f "$SKILL_LOCK" ]]; then
    upstream=" $(jq -r '.skills // {} | keys | join(" ")' "$SKILL_LOCK") "
  fi
  for skill in "$AGENT_SKILLS"/*; do
    name="$(basename "$skill")"
    if [[ ! -f "$skill/SKILL.md" ]]; then
      if [[ -L "$skill" || -d "$skill" ]]; then
        say "$skill has no SKILL.md, so neither agent loads it"
      fi
      continue
    fi
    link="$CLAUDE_SKILLS/$name"
    if [[ ! -e "$link" && ! -L "$link" ]]; then
      if [[ "$check" == true ]]; then
        say "$link is missing, so Claude Code does not load the $name skill"
      else
        mkdir -p "$CLAUDE_SKILLS"
        ln -s "$skill" "$link"
      fi
    elif [[ "$(resolve_dir "$link")" != "$(resolve_dir "$skill")" ]]; then
      say "$link is not $skill, so Claude Code and Codex load different $name skills"
    fi
    # Skills installed by the skills CLI come from upstream and are fixed there.
    if [[ "$upstream" != *" $name "* ]]; then
      skill_problems "$skill" "$name"
    fi
  done
}

run() {
  if command -v codex >/dev/null && ! command -v python3 >/dev/null; then
    echo "Install Python 3 to verify Codex hooks and skills." >&2
    exit 1
  fi
  codex_config
  claude_hooks
  codex_hooks_json
  hooks_outside_manifest
  skills
  if command -v codex >/dev/null; then
    CODEX_HOME="$CODEX_HOME" python3 -I "$LIB/codex_check.py" "$hooks" "$CLAUDE_SKILLS"
  fi
}

if [[ "$check" == true ]]; then
  run | tee "$tmp/drift"
  [[ ! -s "$tmp/drift" ]]
else
  run
fi
