import concurrent.futures
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


HOOKS = Path(__file__).resolve().parents[1] / "agents/hooks"


class HookEffects(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name).resolve()
        self.env = dict(os.environ, HOME=str(self.home), TMPDIR=str(self.home))
        self.payload = {"session_id": "session", "cwd": str(self.home)}

    def dispatch_twice(self, script, **fields):
        payload = json.dumps({**self.payload, **fields})

        def run():
            return subprocess.check_output(["bash", str(HOOKS / script)], input=payload,
                                           env=self.env, text=True)

        with concurrent.futures.ThreadPoolExecutor() as pool:
            results = [pool.submit(run) for _ in range(2)]
        messages = [json.loads(r.result()) for r in results if r.result()]
        self.assertEqual(len(messages), 1)
        return messages[0]["hookSpecificOutput"]

    def test_status_once_per_start_and_compaction(self):
        subprocess.run(["git", "init", "-q", str(self.home)], check=True)
        status = self.home / ".status/STATUS.md"
        status.parent.mkdir()
        status.write_text("Work in progress")
        transcript = self.home / "session.jsonl"
        for index, source in enumerate(["startup", "compact", "compact", "resume"]):
            transcript.write_text("{}\\n" * index)
            message = self.dispatch_twice("status-loader.sh", source=source,
                                          transcript_path=str(transcript))
            self.assertIn("Work in progress", message["additionalContext"])

    def test_docs_once_per_tool_call(self):
        for call in ("a", "b"):
            message = self.dispatch_twice("humanize-doc-reminder.sh", tool_use_id=call)
            self.assertIn("humanizer:humanize", message["additionalContext"])

    def test_github_denies_first_write_once(self):
        message = self.dispatch_twice("github-rules.sh", tool_name="mcp__github__github_write_api_call")
        self.assertEqual(message["permissionDecision"], "deny")


if __name__ == "__main__":
    unittest.main()
