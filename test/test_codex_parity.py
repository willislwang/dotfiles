import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


INSTALL = Path(__file__).resolve().parents[1] / "agents/install.sh"


class CodexParity(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name).resolve()
        self.codex = self.home / ".codex"
        self.config = self.codex / "config.toml"
        self.claude = self.home / ".claude"
        self.env = dict(os.environ, HOME=str(self.home), CODEX_HOME=str(self.codex),
                        CLAUDE_CONFIG_DIR=str(self.claude))
        self.install()
        self.assertIn("trust", self.check(drift=True).lower())

    def install(self):
        subprocess.run(["bash", str(INSTALL)], env=self.env, cwd=self.home,
                       check=True, stdout=subprocess.PIPE)

    def check(self, drift=False):
        result = subprocess.run(["bash", str(INSTALL), "--check"], env=self.env,
                                cwd=self.home, capture_output=True, text=True)
        self.assertEqual(result.returncode, int(drift), result.stderr + result.stdout)
        if not drift:
            self.assertEqual(result.stdout, "")
        return result.stdout

    def trust_fixture(self):
        from importlib.util import module_from_spec, spec_from_file_location
        spec = spec_from_file_location("codex_check", INSTALL.parent / "lib/codex_check.py")
        checker = module_from_spec(spec)
        spec.loader.exec_module(checker)
        hooks, _ = checker.inventory(self.home, self.env)
        with self.config.open("a") as out:
            for hook in hooks["hooks"]:
                self.assertEqual(Path(hook["sourcePath"]), self.config)
                print(f'\n[hooks.state."{hook["key"]}"]', file=out)
                print(f'trusted_hash = "{hook["currentHash"]}"', file=out)
        self.check()

    def test_disabled_trusted_hooks(self):
        self.trust_fixture()
        self.config.write_text(self.config.read_text().replace(
            "trusted_hash =", "enabled = false\ntrusted_hash ="))
        self.assertIn("disabled", self.check(drift=True))

    def test_new_codex_home_requires_fresh_trust(self):
        self.trust_fixture()
        new = self.home / "session"
        new.mkdir()
        shutil.copy(self.config, new)
        self.env["CODEX_HOME"] = str(new)
        self.assertIn("trust", self.check(drift=True).lower())

    def test_claude_hooks_globally_disabled(self):
        self.trust_fixture()
        path = self.claude / "settings.json"
        settings = json.loads(path.read_text())
        settings["disableAllHooks"] = True
        path.write_text(json.dumps(settings))
        self.assertIn("disableAllHooks", self.check(drift=True))

    def test_duplicate_skill(self):
        self.trust_fixture()
        for root in (self.home / ".agents", self.codex):
            skill = root / "skills/example"
            skill.mkdir(parents=True)
            (skill / "SKILL.md").write_text("---\nname: example\ndescription: Test\n---\nSample\n")
        self.install()
        self.assertIn("ambiguous", self.check(drift=True))

    def test_skill_loading(self):
        self.trust_fixture()
        skill = self.home / ".agents/skills/example"
        skill.mkdir(parents=True)
        (skill / "SKILL.md").write_text('---\nname: example\ndescription: ""\n---\nSample\n')
        self.install()
        self.assertIn("description", self.check(drift=True))
        (skill / "SKILL.md").write_text("---\nname: example\ndescription: Test\n---\nSample\n")
        self.check()
        extra = self.claude / "skills/extra"
        extra.mkdir()
        (extra / "SKILL.md").write_text("---\nname: extra\ndescription: Extra\n---\nSample\n")
        self.assertIn("extra", self.check(drift=True))
        (self.codex / "skills/extra").symlink_to(extra)
        self.check()


if __name__ == "__main__":
    unittest.main()
