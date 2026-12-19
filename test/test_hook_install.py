import json
import os
from pathlib import Path
import subprocess
import tempfile
import tomllib
import unittest


AGENTS = Path(__file__).resolve().parents[1] / "agents"


class MixedHookGroups(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        home = Path(temp.name)
        self.claude = home / ".claude/settings.json"
        self.legacy = home / ".codex/hooks.json"
        self.codex = home / ".codex/config.toml"
        self.claude.parent.mkdir()
        self.codex.parent.mkdir()
        self.env = dict(
            os.environ,
            HOME=str(home),
            CODEX_HOME=str(self.codex.parent),
            CLAUDE_CONFIG_DIR=str(self.claude.parent),
        )
        self.siblings = [
            {"type": "command", "command": "echo before", "timeout": 3},
            {"type": "command", "command": "echo after", "timeout": 4},
        ]
        old = {"type": "command", "command": f"bash {AGENTS}/hooks/obsolete.sh", "timeout": 5}
        self.retired = ["github-rules.sh", "humanize-doc-reminder.sh"]
        reminders = [dict(old, command=f"bash {AGENTS}/hooks/{name}") for name in self.retired]
        self.mixed = [self.siblings[0], old, *reminders, self.siblings[1]]

    def install(self, path):
        def run():
            subprocess.run(
                ["bash", str(AGENTS / "install.sh")],
                env=self.env,
                check=True,
                stdout=subprocess.PIPE,
            )

        run()
        first = path.read_bytes()
        run()
        self.assertEqual(path.read_bytes(), first)

    def check_groups(self, config):
        groups = config["hooks"]["PreToolUse"]
        self.assertEqual(
            [g for g in groups if g.get("matcher") == "Bash"],
            [{"matcher": "Bash", "hooks": self.siblings}],
        )
        for name in ["obsolete.sh", *self.retired]:
            self.assertNotIn(name, json.dumps(config))

    def check_json(self, path):
        group = {"matcher": "Bash", "hooks": self.mixed}
        path.write_text(json.dumps({"hooks": {"PreToolUse": [group]}}))
        self.install(path)
        self.check_groups(json.loads(path.read_text()))

    def test_claude(self):
        self.check_json(self.claude)

    def test_legacy_codex(self):
        self.check_json(self.legacy)

    def test_failed_config_validation_preserves_legacy_hooks(self):
        legacy = {"hooks": {"PreToolUse": [{"matcher": "Bash", "hooks": self.mixed}]}}
        self.legacy.write_text(json.dumps(legacy))
        original = "features.omit_skill_descriptions = true\n"
        self.codex.write_text(original)
        result = subprocess.run(["bash", str(AGENTS / "install.sh")], env=self.env,
                                capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.codex.read_text(), original)
        self.assertEqual(json.loads(self.legacy.read_text()), legacy)

    def test_codex_config(self):
        tables = ['[[hooks.PreToolUse]]', 'matcher = "Bash"']
        for hook in self.mixed:
            tables.append("[[hooks.PreToolUse.hooks]]")
            tables.extend(f"{k} = {json.dumps(v)}" for k, v in hook.items())
        self.codex.write_text("\n".join(tables) + "\n")
        self.install(self.codex)
        self.check_groups(tomllib.loads(self.codex.read_text()))


if __name__ == "__main__":
    unittest.main()
