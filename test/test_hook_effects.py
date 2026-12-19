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

    def test_no_docs_reminder(self):
        self.assertFalse((HOOKS / "humanize-doc-reminder.sh").exists())

    def test_no_github_write_blocker(self):
        self.assertFalse((HOOKS / "github-rules.sh").exists())


if __name__ == "__main__":
    unittest.main()
