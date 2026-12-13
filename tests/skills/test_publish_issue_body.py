"""Offline tests for the refinement publish-issue-body helper; the GitHub transport is faked."""

import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
helper = load_script("publish_issue_body", ROOT / ".agents/skills/refinement/scripts/publish_issue_body.py")

ENDPOINT = "repos/acme/demo/issues/7"
BASE = "## Ziel\n\nalt\n"
DRAFT = "## Ziel\n\nneu\n"


def issue(body, updated="2026-01-01T00:00:00Z"):
    return {"body": body, "updated_at": updated}


def run(*replies, body=DRAFT, base=BASE, **kwargs):
    with patch.object(helper, "request", side_effect=list(replies)) as api:
        result = helper.publish_issue_body("acme/demo", 7, body, base, **kwargs)
    return result, api


def main_exit(replies, body=DRAFT, base=BASE):
    with tempfile.TemporaryDirectory() as tmp:
        body_file, base_file = Path(tmp, "body.md"), Path(tmp, "base.md")
        body_file.write_text(body, encoding="utf-8")
        base_file.write_text(base, encoding="utf-8")
        argv = [
            "publish_issue_body.py",
            "--repo",
            "acme/demo",
            "--issue",
            "7",
            "--body-file",
            str(body_file),
            "--base-body-file",
            str(base_file),
        ]
        out, err = io.StringIO(), io.StringIO()
        with (
            patch.object(sys, "argv", argv),
            patch.object(helper, "request", side_effect=list(replies)) as api,
            patch("sys.stdout", out),
            patch("sys.stderr", err),
        ):
            code = helper.main()
    return code, out.getvalue(), err.getvalue(), api


class PublishIssueBodyTests(unittest.TestCase):
    def test_writes_draft_and_verifies_by_rereading(self):
        result, api = run(issue(BASE), None, issue(DRAFT, "2026-01-02T00:00:00Z"))
        self.assertEqual(
            result,
            {
                "repository": "acme/demo",
                "issue": 7,
                "result": "updated",
                "updatedAtBefore": "2026-01-01T00:00:00Z",
                "updatedAtAfter": "2026-01-02T00:00:00Z",
            },
        )
        self.assertEqual(api.call_args_list[1].args, ("PATCH", ENDPOINT, {"body": DRAFT}))
        self.assertEqual(api.call_count, 3)

    def test_trailing_newline_is_no_difference_before_or_after_write(self):
        result, api = run(issue(BASE.rstrip()), None, issue(DRAFT.rstrip()))
        self.assertEqual(result["result"], "updated")
        self.assertEqual(api.call_count, 3)

    def test_foreign_change_is_a_conflict_without_patch(self):
        code, out, err, api = main_exit([issue(BASE + "\nNutzerergänzung\n")])
        self.assertEqual(code, 2)
        self.assertEqual(json.loads(out)["result"], "conflict")
        self.assertIn("+Nutzerergänzung", err)
        self.assertEqual([call.args[0] for call in api.call_args_list], ["GET"])

    def test_body_already_equal_to_draft_is_unchanged_without_patch(self):
        result, api = run(issue(DRAFT.rstrip()))
        self.assertEqual(result["result"], "unchanged")
        self.assertEqual(api.call_count, 1)

    def test_diverging_read_back_is_a_mismatch(self):
        code, out, _, api = main_exit([issue(BASE), None, issue(BASE)])
        self.assertEqual(code, 1)
        self.assertEqual(json.loads(out)["result"], "mismatch")
        self.assertEqual(api.call_count, 3)

    def test_dry_run_reports_without_writing(self):
        result, api = run(issue(BASE), dry_run=True)
        self.assertEqual(result["result"], "dry-run")
        self.assertEqual(api.call_count, 1)

    def test_missing_body_counts_as_empty(self):
        result, _ = run(issue(None), None, issue(DRAFT), base="")
        self.assertEqual(result["result"], "updated")

    def test_invalid_repository_is_rejected_before_any_request(self):
        with patch.object(helper, "request") as api, self.assertRaisesRegex(ValueError, "owner/name"):
            helper.publish_issue_body("acme/demo/x", 7, DRAFT, BASE)
        api.assert_not_called()

    def test_api_error_exits_one_with_message(self):
        code, out, err, _ = main_exit([OSError("GitHub API GET failed")])
        self.assertEqual((code, out), (1, ""))
        self.assertIn("GitHub API GET failed", err)

    def test_api_timeout_after_patch_exits_one_with_message(self):
        code, _, err, _ = main_exit([issue(BASE), None, subprocess.TimeoutExpired("gh", 60)])
        self.assertEqual(code, 1)
        self.assertIn("Publishing the issue body failed", err)

    def test_file_outside_working_and_temp_directories_is_rejected(self):
        argv = [
            "publish_issue_body.py",
            "--repo",
            "acme/demo",
            "--issue",
            "7",
            "--body-file",
            __file__,
            "--base-body-file",
            __file__,
        ]
        err = io.StringIO()
        with (
            tempfile.TemporaryDirectory() as cwd,
            tempfile.TemporaryDirectory() as tmp,
            patch.object(sys, "argv", argv),
            patch.object(helper.os, "getcwd", return_value=cwd),
            patch.object(helper.tempfile, "gettempdir", return_value=tmp),
            patch.object(helper, "request") as api,
            patch("sys.stderr", err),
        ):
            code = helper.main()
        self.assertEqual(code, 1)
        message = err.getvalue()
        self.assertIn("outside the working and temp directories", message)
        self.assertIn(f"(allowed: {os.path.realpath(cwd)}, {os.path.realpath(tmp)})", message)
        api.assert_not_called()

    def test_successful_main_prints_json_and_exits_zero(self):
        code, out, _, _ = main_exit([issue(BASE), None, issue(DRAFT)])
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["result"], "updated")


if __name__ == "__main__":
    unittest.main()
