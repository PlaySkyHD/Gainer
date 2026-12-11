"""Exercise the privileged workflow's real bootstrap without network or secrets."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHA = "a" * 40
HELPERS = [".agents/skills/create-pull-request/scripts/issue_linkage.py", "scripts/github_api.py"]


def bootstrap_command():
    text = (ROOT / ".github/workflows/issue-linkage.yml").read_text()
    step = text.split("      - name: Load trusted main helpers\n", 1)[1]
    block = step.split("        run: |\n", 1)[1].split("      - name:", 1)[0]
    return "\n".join(line[10:] for line in block.splitlines() if line.strip())


class WorkflowTriggerTests(unittest.TestCase):
    def test_pull_request_trigger_and_no_pr_checkout(self):
        text = (ROOT / ".github/workflows/issue-linkage.yml").read_text()
        triggers = text.split("\non:\n", 1)[1].split("\npermissions:", 1)[0]
        active = [line for line in triggers.splitlines() if not line.lstrip().startswith("#")]
        self.assertIn("  pull_request:", active)
        self.assertNotIn("pull_request_target", "\n".join(active))
        self.assertNotIn("actions/checkout", text)


class WorkflowBootstrapTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        bin_path = self.root / "bin"
        bin_path.mkdir()
        gh = bin_path / "gh"
        gh.write_text(
            f"#!{sys.executable}\n"
            """import base64, json, os, sys
with open(os.environ["CALL_LOG"], "a") as log:
    log.write(json.dumps(sys.argv[1:]) + "\\n")
endpoint = sys.argv[2]
if endpoint == "repos/PlaySkyHD/Gainer/git/ref/heads/main":
    print(os.environ["TEST_SHA"])
elif os.environ.get("FAIL_DOWNLOAD"):
    sys.exit(19)
else:
    print(base64.b64encode(("# trusted " + endpoint + "\\n").encode()).decode())
"""
        )
        gh.chmod(0o700)
        self.env = dict(
            os.environ,
            PATH=str(bin_path) + os.pathsep + os.environ["PATH"],
            CALL_LOG=str(self.root / "calls.jsonl"),
            TEST_SHA=SHA,
        )

    def run_bootstrap(self, **env):
        return subprocess.run(
            ["bash", "--noprofile", "--norc", "-c", bootstrap_command()],
            cwd=self.root,
            env=dict(self.env, **env),
            text=True,
            capture_output=True,
            check=False,
        )

    def calls(self):
        return [json.loads(line) for line in (self.root / "calls.jsonl").read_text().splitlines()]

    def test_only_fixed_upstream_helpers_are_loaded_from_one_immutable_main_sha(self):
        result = self.run_bootstrap()
        self.assertEqual(0, result.returncode, result.stderr)
        endpoints = [call[1] for call in self.calls()]
        self.assertEqual(
            ["repos/PlaySkyHD/Gainer/git/ref/heads/main"]
            + [f"repos/PlaySkyHD/Gainer/contents/{path}?ref={SHA}" for path in HELPERS],
            endpoints,
        )
        for path, endpoint in zip(HELPERS, endpoints[1:], strict=True):
            self.assertEqual("# trusted " + endpoint + "\n", (self.root / path).read_text())

    def test_invalid_revision_stops_before_downloading_or_running_code(self):
        result = self.run_bootstrap(TEST_SHA="main; touch injected")
        self.assertNotEqual(0, result.returncode)
        self.assertIn("Invalid trusted main revision", result.stderr)
        self.assertEqual(1, len(self.calls()))
        self.assertFalse((self.root / "injected").exists())

    def test_download_failure_stops_before_the_next_helper(self):
        result = self.run_bootstrap(FAIL_DOWNLOAD="1")
        self.assertNotEqual(0, result.returncode)
        self.assertEqual(2, len(self.calls()))
        self.assertFalse((self.root / HELPERS[1]).exists())


if __name__ == "__main__":
    unittest.main()
