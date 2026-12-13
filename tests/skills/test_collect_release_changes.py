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
from unittest import mock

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
    """GitHub API double: pulls, issue search and issue comments, each paginated by 100."""

    def __init__(self, pulls=(), fail=False, issues=(), comments=None, fail_on=""):
        self.pulls = list(pulls)
        self.fail = fail
        self.issues = list(issues)
        self.comments = comments or {}
        self.fail_on = fail_on
        self.endpoints = []

    def __call__(self, method, endpoint, payload=None):
        self.endpoints.append(endpoint)
        if self.fail or (self.fail_on and self.fail_on in endpoint):
            raise OSError("GitHub API GET failed: HTTP 502")
        page = int(endpoint.rsplit("page=", 1)[1])
        window = slice((page - 1) * 100, page * 100)
        if endpoint.startswith("search/issues"):
            return {"total_count": len(self.issues), "items": self.issues[window]}
        if "/comments" in endpoint:
            number = int(endpoint.split("/issues/", 1)[1].split("/", 1)[0])
            return self.comments.get(number, [])[window]
        return self.pulls[window]


def issue(number):
    return {"number": number, "title": f"Issue {number}", "html_url": f"https://github.com/{REPO}/issues/{number}"}


def comment(number, body, index=0, association="OWNER"):
    return {
        "body": body,
        "html_url": f"https://github.com/{REPO}/issues/{number}#issuecomment-{index}",
        "author_association": association,
    }


def pending(sha):
    return f"**Nachweis nach Merge: offen (wartet auf Release, Merge {sha}).**"


NOTE = "> [!NOTE]\n> 🤖 **Agent responding on behalf of someone**\n\n"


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

    def test_pending_verification_after_note_prefix_before_last_tag_is_in_target(self):
        merged = self.commit("merge of the fix")
        self.git("tag", "v0.2.0")
        self.commit("later work")
        body = NOTE + pending(merged) + "\n\nBefehl: `docker inspect x`\nErwartet: 10m.\n"
        api = FakePulls(issues=[issue(7)], comments={7: [comment(7, "Vorher.", 1), comment(7, body, 2)]})
        code, data = self.run_collect(api)
        self.assertEqual(0, code, data)
        self.assertEqual(
            [
                {
                    "issue": 7,
                    "title": "Issue 7",
                    "url": f"https://github.com/{REPO}/issues/7",
                    "commentUrl": f"https://github.com/{REPO}/issues/7#issuecomment-2",
                    "mergeSha": merged,
                    "inTarget": True,
                    "knownCommit": True,
                    "details": body[len(NOTE) :],
                }
            ],
            data["pendingVerifications"],
        )
        search = next(e for e in api.endpoints if e.startswith("search/issues"))
        self.assertIn("%22Nachweis%20nach%20Merge%22%20in%3Acomments", search)

    def test_result_line_closes_and_quoted_marker_is_ignored(self):
        self.git("tag", "v0.2.0")
        merged = self.commit("merge")
        comments = {
            3: [comment(3, pending(merged)), comment(3, NOTE + "**Nachweis nach Merge: bestanden.**\nLog ok.")],
            4: [comment(4, "> " + pending(merged))],
        }
        code, data = self.run_collect(FakePulls(issues=[issue(3), issue(4)], comments=comments))
        self.assertEqual(0, code, data)
        self.assertEqual([], data["pendingVerifications"])

    def test_comments_of_outsiders_neither_close_nor_open(self):
        self.git("tag", "v0.2.0")
        merged = self.commit("merge")
        comments = {
            3: [
                comment(3, pending(merged), 1, "COLLABORATOR"),
                comment(3, "**Nachweis nach Merge: bestanden.**", 2, "NONE"),
            ],
            4: [comment(4, pending(merged), 1, "CONTRIBUTOR")],
        }
        code, data = self.run_collect(FakePulls(issues=[issue(3), issue(4)], comments=comments))
        self.assertEqual(0, code, data)
        self.assertEqual([3], [e["issue"] for e in data["pendingVerifications"]])

    def test_merge_outside_target_and_unknown_sha_are_not_due(self):
        self.git("tag", "v0.2.0")
        self.commit("on main")
        self.git("checkout", "-q", "-b", "side", self.first)
        side = self.commit("side branch only")
        self.git("checkout", "-q", "main")
        unknown = "0123456789abcdef0123456789abcdef01234567"
        comments = {5: [comment(5, pending(side))], 6: [comment(6, pending(unknown))]}
        code, data = self.run_collect(FakePulls(issues=[issue(6), issue(5)], comments=comments))
        self.assertEqual(0, code, data)
        entries = {e["issue"]: (e["inTarget"], e["knownCommit"]) for e in data["pendingVerifications"]}
        self.assertEqual({5: (False, True), 6: (False, False)}, entries)

    def test_invalid_sha_is_dropped_without_git(self):
        self.git("tag", "v0.2.0")
        self.commit("merge")
        comments = {
            8: [comment(8, pending("abc1234"))],
            9: [comment(9, pending("--output=/tmp/x" + "a" * 24))],
        }
        with mock.patch.object(collect_release_changes.subprocess, "run", wraps=subprocess.run) as run:
            code, data = self.run_collect(FakePulls(issues=[issue(8), issue(9)], comments=comments))
        self.assertEqual(0, code, data)
        self.assertEqual([], data["pendingVerifications"])
        for call in run.call_args_list:
            self.assertNotIn("abc1234", " ".join(call.args[0]) + str(call.kwargs.get("input")))

    def test_search_and_comments_are_paginated(self):
        self.git("tag", "v0.2.0")
        merged = self.commit("merge")
        issues = [issue(n) for n in range(100, 200)] + [issue(42)]
        filler = [comment(42, "Zwischenstand.", n) for n in range(100)]
        api = FakePulls(issues=issues, comments={42: [*filler, comment(42, pending(merged), 100)]})
        code, data = self.run_collect(api)
        self.assertEqual(0, code, data)
        self.assertEqual([42], [e["issue"] for e in data["pendingVerifications"]])
        self.assertIn(f"repos/{REPO}/issues/42/comments?per_page=100&page=2", api.endpoints)

    def test_search_failure_fails_instead_of_empty_list(self):
        self.git("tag", "v0.2.0")
        self.commit("merge")
        code, err = self.run_collect(FakePulls(fail_on="search/"))
        self.assertEqual(1, code)
        self.assertIn("HTTP 502", err)

    def test_incomplete_search_fails_instead_of_partial_list(self):
        self.git("tag", "v0.2.0")
        self.commit("merge")

        def api(method, endpoint, payload=None):
            if endpoint.startswith("search/issues"):
                return {"incomplete_results": True, "items": []}
            return []

        code, err = self.run_collect(api)
        self.assertEqual(1, code)
        self.assertIn("incomplete", err)

    def test_unreadable_search_response_fails(self):
        self.git("tag", "v0.2.0")
        self.commit("merge")
        code, err = self.run_collect(lambda method, endpoint, payload=None: [] if endpoint.startswith("repos/") else {})
        self.assertEqual(1, code)
        self.assertIn("search/issues", err)


if __name__ == "__main__":
    unittest.main()
