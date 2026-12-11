"""Collect script of the release skill against a temporary Git repository, without network."""

import contextlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / ".agents/skills/release/scripts"))
import collect_release_changes  # noqa: E402

REPO = "PlaySkyHD/Gainer"
PROPOSAL = (
    "# Proposal\n\n## Why\n\nWeil {name} fehlt.\n\n## What Changes\n\n- {name} kommt.\n\n## Capabilities\n\n- x\n"
)
GIT_ENV = {
    "GIT_AUTHOR_NAME": "Test",
    "GIT_AUTHOR_EMAIL": "test@example.invalid",
    "GIT_COMMITTER_NAME": "Test",
    "GIT_COMMITTER_EMAIL": "test@example.invalid",
    "GIT_CONFIG_GLOBAL": os.devnull,
    "GIT_CONFIG_NOSYSTEM": "1",
}


class FakePulls:
    def __init__(self, pulls=(), fail=False):
        self.pulls = list(pulls)
        self.fail = fail

    def __call__(self, method, endpoint, payload=None):
        if self.fail:
            raise OSError("GitHub API GET pulls failed: HTTP 502")
        page = int(endpoint.rsplit("page=", 1)[1])
        return self.pulls[(page - 1) * 100 : page * 100]


class CollectTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.repo = Path(self.temp.name)
        self.git("init", "-q", "-b", "main")
        self.write("apps/mobile/pubspec.yaml", "name: gainer\nversion: 0.1.0+1\n")
        self.first = self.commit("initial")

    def git(self, *args):
        env = dict(os.environ, **GIT_ENV)
        return subprocess.run(
            ["git", *args], cwd=self.repo, env=env, check=True, capture_output=True, text=True
        ).stdout.strip()

    def write(self, path, text):
        target = self.repo / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text)

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-q", "--allow-empty", "-m", message)
        return self.git("rev-parse", "HEAD")

    def archive(self, folder, capabilities=()):
        name = folder[11:]
        self.write(f"openspec/changes/archive/{folder}/proposal.md", PROPOSAL.format(name=name))
        for capability in capabilities:
            self.write(f"openspec/changes/archive/{folder}/specs/{capability}/spec.md", "## ADDED Requirements\n")
        return self.commit(f"archive {name}")

    def run_collect(self, api=None, *args):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = collect_release_changes.main(
                ["--target", "main", "--repo", REPO, *args], request=api or FakePulls(), cwd=self.repo
            )
        return code, (json.loads(out.getvalue()) if code == 0 else err.getvalue())

    def test_range_since_tag_lists_new_changes_and_pulls_without_change(self):
        self.archive("2026-11-01-old-change", ["meal-tracking"])
        self.git("tag", "v0.2.0")
        tagged = self.git("rev-parse", "HEAD")
        change_sha = self.archive("2026-12-01-new-set-logging", ["training-session", "agent-workflows"])
        self.write("README.md", "docs\n")
        plain_sha = self.commit("docs only")
        pulls = [
            {
                "number": 11,
                "title": "Neues Set-Logging",
                "html_url": "u11",
                "merged_at": "x",
                "merge_commit_sha": change_sha,
            },
            {"number": 12, "title": "Doku", "html_url": "u12", "merged_at": "x", "merge_commit_sha": plain_sha},
            {"number": 13, "title": "Abgelehnt", "html_url": "u13", "merged_at": None, "merge_commit_sha": plain_sha},
            {"number": 5, "title": "Vor dem Tag", "html_url": "u5", "merged_at": "x", "merge_commit_sha": tagged},
        ]
        code, data = self.run_collect(FakePulls(pulls))
        self.assertEqual(0, code, data)
        self.assertEqual("v0.2.0", data["lastTag"])
        self.assertEqual(tagged, data["lastTagSha"])
        self.assertEqual({"patch": "0.2.1", "minor": "0.3.0", "major": "1.0.0"}, data["nextVersions"])
        self.assertFalse(data["empty"])
        self.assertEqual(1, len(data["changes"]))
        change = data["changes"][0]
        self.assertEqual("new-set-logging", change["name"])
        self.assertEqual("openspec/changes/archive/2026-12-01-new-set-logging", change["archivePath"])
        self.assertEqual(["agent-workflows", "training-session"], change["capabilities"])
        self.assertEqual("Weil new-set-logging fehlt.", change["why"])
        self.assertEqual("- new-set-logging kommt.", change["whatChanges"])
        self.assertEqual([{"number": 12, "title": "Doku", "url": "u12"}], data["pullRequests"])

    def test_change_without_capability_keeps_empty_list(self):
        self.git("tag", "v0.2.0")
        self.archive("2026-12-02-tooling-only")
        code, data = self.run_collect()
        self.assertEqual(0, code, data)
        self.assertEqual([], data["changes"][0]["capabilities"])

    def test_target_on_tag_is_empty(self):
        self.archive("2026-11-01-old-change", ["meal-tracking"])
        self.git("tag", "v0.2.0")
        code, data = self.run_collect(FakePulls(fail=True))
        self.assertEqual(0, code, data)
        self.assertTrue(data["empty"])
        self.assertEqual([], data["changes"])

    def test_highest_tag_is_semver_sorted(self):
        self.git("tag", "v0.9.0")
        self.commit("next")
        self.git("tag", "v0.10.0")
        self.git("tag", "release-candidate")
        code, data = self.run_collect()
        self.assertEqual(0, code, data)
        self.assertEqual("v0.10.0", data["lastTag"])
        self.assertTrue(data["empty"])

    def test_without_tag_uses_whole_history_and_pubspec_base(self):
        self.archive("2026-11-01-first", ["meal-tracking"])
        self.archive("2026-11-02-second", ["operations"])
        code, data = self.run_collect()
        self.assertEqual(0, code, data)
        self.assertIsNone(data["lastTag"])
        self.assertIsNone(data["lastTagSha"])
        self.assertEqual({"patch": "0.1.1", "minor": "0.2.0", "major": "1.0.0"}, data["nextVersions"])
        self.assertEqual(["first", "second"], [c["name"] for c in data["changes"]])

    def test_unknown_target_fails(self):
        code, err = self.run_collect(None, "--target", "no-such-ref")
        self.assertEqual(1, code)
        self.assertIn("git rev-parse failed", err)

    def test_api_failure_fails_instead_of_empty_list(self):
        self.git("tag", "v0.2.0")
        self.archive("2026-12-02-new")
        code, err = self.run_collect(FakePulls(fail=True))
        self.assertEqual(1, code)
        self.assertIn("HTTP 502", err)


if __name__ == "__main__":
    unittest.main()
