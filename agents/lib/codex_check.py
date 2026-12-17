"""Compare the shared setup with the hooks and skills Codex actually loads."""

import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import threading


def inventory(cwd, env):
    with subprocess.Popen(
        ["codex", "app-server"], cwd=cwd, env=env, text=True,
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        start_new_session=True,
    ) as server:
        def send(message):
            print(json.dumps(message), file=server.stdin, flush=True)

        def request(number, method, **params):
            send(dict(id=number, method=method, params=params))
            for line in server.stdout:
                response = json.loads(line)
                if response.get("id") == number:
                    if "error" in response:
                        raise RuntimeError(f"{method} failed (code {response['error']['code']})")
                    return response["result"]
            raise RuntimeError(f"app-server stopped during {method}")

        # The npm launcher starts a separate Codex process. Close both on timeout.
        timeout = threading.Timer(30, os.killpg, args=(server.pid, signal.SIGKILL))
        timeout.start()
        try:
            request(1, "initialize", clientInfo={"name": "dotfiles", "version": "1"})
            send({"method": "initialized"})
            hooks = request(2, "hooks/list", cwds=[str(cwd)])
            skills = request(3, "skills/list", cwds=[str(cwd)], forceReload=True)
            return hooks["data"][0], skills["data"][0]
        finally:
            timeout.cancel()
            server.stdin.close()
            try:
                server.wait(timeout=2)
            except subprocess.TimeoutExpired:
                os.killpg(server.pid, signal.SIGKILL)


def check_hooks(result, wanted):
    for error in result["errors"]:
        print(f"Codex hook error: {error}")
    for entry in wanted:
        command = entry["command"]
        event = entry["event"]
        matches = [hook for hook in result["hooks"]
                   if hook["command"] == command
                   and hook["eventName"] == event[0].lower() + event[1:]
                   and hook["matcher"] == entry["matcher"]]
        name = Path(command).name
        if len(matches) != 1:
            print(f"Codex loaded {len(matches)} matching hooks for {name}, expected 1")
        for hook in matches:
            if not hook["enabled"]:
                print(f"Codex hook {name} is disabled. Enable it in /hooks.")
            if hook["trustStatus"] != "trusted":
                print(f"Review and trust {name} in Codex /hooks ({hook['sourcePath']})")


def check_skills(result, claude):
    names = {}
    loaded = set()
    for skill in result["skills"]:
        if skill["enabled"]:
            path = Path(skill["path"]).resolve()
            loaded.add(path)
            names.setdefault(skill["name"], set()).add(path)
    errors = {Path(e["path"]).resolve(): e["message"] for e in result["errors"]}
    expected = {path.resolve() for root in (Path.home() / ".agents/skills", claude)
                for path in root.glob("*/SKILL.md") if path.is_file()}
    for name, paths in names.items():
        if len(paths) > 1 and paths & expected:
            print(f"Codex skill {name} is ambiguous: {', '.join(map(str, sorted(paths)))}")
    for path in sorted(expected - loaded):
        print(f"Codex did not load {path}: {errors.get(path, 'missing or disabled')}")


if __name__ == "__main__":
    try:
        hooks, skills = inventory(Path.cwd(), os.environ)
        check_hooks(hooks, json.loads(sys.argv[1]))
        check_skills(skills, Path(sys.argv[2]))
    except (OSError, ValueError, RuntimeError, KeyError, IndexError, TypeError) as error:
        sys.exit(f"Could not verify Codex hooks and skills: {error}")
