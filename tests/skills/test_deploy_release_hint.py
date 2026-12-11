"""Release hint of manual production deploys (#627), offline against a faked GitHub API."""

import contextlib
import io
import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import deploy_release_hint as hint  # noqa: E402

REPO = "octo/gainer"
RELEASE_SHA = "a" * 40
OTHER_SHA = "b" * 40
WARNING = "::warning::"
UNAVAILABLE = "Release-Abgleich nicht möglich"


def fake_api(responses):
    def request(method, endpoint, payload=None):
        result = responses[endpoint]
        if isinstance(result, Exception):
            raise result
        return result

    return request


RELEASED = {
    f"repos/{REPO}/releases/latest": {"tag_name": "v0.2.0"},
    f"repos/{REPO}/commits/v0.2.0": {"sha": RELEASE_SHA},
}


def run(args, responses):
    out, err = io.StringIO(), io.StringIO()
    with (
        patch.object(hint.github_api, "request", side_effect=fake_api(responses)),
        contextlib.redirect_stdout(out),
        contextlib.redirect_stderr(err),
    ):
        code = hint.main(args)
    return code, out.getvalue(), err.getvalue()


class DeployReleaseHintTests(unittest.TestCase):
    def test_matching_release(self):
        code, out, err = run(["--repo", REPO, "--sha", RELEASE_SHA], RELEASED)
        self.assertEqual(0, code)
        self.assertIn("entspricht Release `v0.2.0`", out)
        self.assertEqual("", err)

    def test_deviating_release_warns(self):
        code, out, err = run(["--repo", REPO, "--sha", OTHER_SHA], RELEASED)
        self.assertEqual(0, code)
        self.assertIn("weicht von Release `v0.2.0` (`aaaaaaa`) ab", out)
        self.assertIn(WARNING, err)
        self.assertNotIn(WARNING, out)

    def test_no_published_release(self):
        responses = {f"repos/{REPO}/releases/latest": OSError("gh: Not Found (HTTP 404)")}
        code, out, err = run(["--repo", REPO, "--sha", OTHER_SHA], responses)
        self.assertEqual(0, code)
        self.assertIn("Noch kein veröffentlichtes Release", out)
        self.assertEqual("", err)

    def test_api_failure_warns_without_failing(self):
        responses = {f"repos/{REPO}/releases/latest": OSError("gh: Server Error (HTTP 502)")}
        code, out, err = run(["--repo", REPO, "--sha", OTHER_SHA], responses)
        self.assertEqual(0, code)
        self.assertIn(UNAVAILABLE, out)
        self.assertIn(WARNING, err)

    def test_cli_timeout_warns_without_failing(self):
        responses = {f"repos/{REPO}/releases/latest": subprocess.TimeoutExpired(["gh"], 60)}
        code, out, err = run(["--repo", REPO, "--sha", OTHER_SHA], responses)
        self.assertEqual(0, code)
        self.assertIn(UNAVAILABLE, out)
        self.assertIn(WARNING, err)

    def test_malformed_response_warns_without_failing(self):
        responses = {f"repos/{REPO}/releases/latest": {"name": "no tag"}}
        code, out, err = run(["--repo", REPO, "--sha", OTHER_SHA], responses)
        self.assertEqual(0, code)
        self.assertIn(UNAVAILABLE, out)
        self.assertIn(WARNING, err)

    def test_invalid_arguments_do_not_call_api(self):
        for args in (["--repo", "not a repo", "--sha", OTHER_SHA], ["--repo", REPO, "--sha", "main"], []):
            with self.subTest(args=args):
                code, out, err = run(args, {})
                self.assertEqual(0, code)
                self.assertIn(UNAVAILABLE, out)
                self.assertIn(WARNING, err)


if __name__ == "__main__":
    unittest.main()
