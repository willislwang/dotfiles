# Checks that a rewritten config.toml differs from the old one only in the dotfiles handlers and the
# skill-descriptions feature.
import json, sys
try:
    import tomllib
except ImportError:
    sys.exit("Updating an existing Codex config requires Python 3.11 or later")
old_path, new_path, wanted, prefix, hooks_changed = sys.argv[1:6]
with open(old_path, "rb") as f:
    expected = tomllib.load(f)
with open(new_path, "rb") as f:
    new = tomllib.load(f)
hooks = expected.get("hooks", {})
events = [e for e in hooks if e != "state"] if hooks_changed == "yes" else []
for event in events:
    kept = []
    for group in hooks[event]:
        handlers = group.get("hooks", [])
        others = [h for h in handlers if not h.get("command", "").startswith(prefix)]
        if not handlers:
            kept.append(group)
        elif others:
            kept.append({**group, "hooks": others})
    hooks[event] = kept
    if not hooks[event]:
        del hooks[event]
for h in json.loads(wanted) if hooks_changed == "yes" else []:
    group = {"matcher": h["matcher"], "hooks": [{"type": "command", "command": h["command"], "timeout": h["timeout"]}]}
    hooks.setdefault(h["event"], []).append(group)
if hooks:
    expected["hooks"] = hooks
expected.setdefault("features", {})["omit_skill_descriptions"] = False
if new != expected:
    sys.exit("the rewritten Codex config.toml has unexpected changes, so it was not written")
