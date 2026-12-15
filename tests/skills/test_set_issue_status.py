"""Offline tests for the set-issue-status helper; the GitHub transport is faked."""

import io
import json
import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import github_api  # noqa: E402

helper = load_script("set_issue_status", ROOT / ".agents/skills/set-issue-status/scripts/set_issue_status.py")

STATUSES = [
    ("S1", "Backlog", "backlog", "OPEN"),
    ("S2", "Todo", "planned", "OPEN"),
    ("S3", "In progress", "started", "OPEN"),
    ("S4", "In review", "started", "OPEN"),
    ("S5", "Done", "completed", "CLOSED"),
    ("S6", "Not planned", "not_planned", "CLOSED"),
    ("S7", "Duplicate", "duplicate", "CLOSED"),
]


def node(sid, name, key, state):
    return {"id": sid, "name": name, "category": {"key": key, "state": state}}


def snapshot(
    status="Todo",
    state="OPEN",
    assignees=("me",),
    statuses=STATUSES,
    next_cursor=None,
    prs=(),
    more_prs=False,
    duplicate_of=None,
    original_id=None,
):
    current = next((s for s in statuses if s[1] == status), None)
    return {
        "viewer": {"login": "me"},
        "repository": {
            "issue": {
                "id": "I_1",
                "state": state,
                "status": {"id": current[0], "name": current[1]} if current else None,
                "duplicateOf": {"id": original_id or f"I_{duplicate_of}", "number": duplicate_of}
                if duplicate_of
                else None,
                "assignees": {"nodes": [{"login": a} for a in assignees], "pageInfo": {"hasNextPage": False}},
                "closedByPullRequestsReferences": {
                    "nodes": [{"number": n, "state": pr_state} for n, pr_state in prs],
                    "pageInfo": {"hasNextPage": more_prs},
                },
            },
            "planningStatuses": {
                "nodes": [node(*s) for s in statuses],
                "pageInfo": {"hasNextPage": bool(next_cursor), "endCursor": next_cursor},
            },
        },
    }


def run(*replies, **kwargs):
    with patch.object(helper, "graphql", side_effect=list(replies)) as api:
        result = helper.set_issue_status("acme/demo", 7, kwargs.pop("name", "In progress"), **kwargs)
    return result, api


class SetIssueStatusTests(unittest.TestCase):
    def test_sets_resolved_id_and_verifies_by_rereading(self):
        result, api = run(snapshot("Todo"), {"setIssueStatus": {}}, snapshot("In progress"))
        self.assertEqual(result["result"], "updated")
        self.assertEqual(result["before"], {"state": "OPEN", "status": "Todo"})
        self.assertEqual(result["after"], {"state": "OPEN", "status": "In progress"})
        self.assertEqual(api.call_args_list[1].args[1], {"issue": "I_1", "status": "S3"})
        self.assertEqual(api.call_count, 3)

    def test_matching_status_is_only_verified_without_write(self):
        result, api = run(snapshot("In progress"))
        self.assertEqual(result["result"], "unchanged")
        self.assertEqual(api.call_count, 1)

    def test_matching_status_still_checks_owner_and_open_closed_state(self):
        foreign = snapshot("In progress", assignees=("other",))
        with self.assertRaisesRegex(helper.Blocked, "blocked-owned"):
            run(foreign)
        reopened = snapshot("Done", state="OPEN")
        with self.assertRaisesRegex(ValueError, "state differs"):
            run(reopened, name="Done")

    def test_dry_run_reports_without_writing(self):
        result, api = run(snapshot("Todo"), dry_run=True)
        self.assertEqual((result["result"], result["statusId"], result["after"]), ("dry-run", "S3", None))
        self.assertEqual(api.call_count, 1)

    def test_status_names_paginate_and_must_be_unique(self):
        first = snapshot("Todo", statuses=STATUSES[:2], next_cursor="c1")
        second = snapshot("Todo", statuses=STATUSES[2:])
        result, api = run(first, second, dry_run=True)
        self.assertEqual(result["statusId"], "S3")
        self.assertEqual(api.call_args_list[1].args[1]["after"], "c1")
        duplicate = STATUSES + [("S9", "In progress", "started", "OPEN")]
        for name, reply in (("In progress", snapshot(statuses=duplicate)), ("Blocked", snapshot())):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "ambiguous|unknown"):
                run(reply, name=name)

    def test_stuck_pagination_fails_closed(self):
        page = snapshot(next_cursor="same")
        with self.assertRaisesRegex(ValueError, "did not advance"):
            run(page, page)

    def test_guards_block_foreign_owner_reopen_and_downgrade_before_writing(self):
        cases: list[tuple] = [
            (snapshot("Todo", assignees=("me", "other")), "In progress", {}, "blocked-owned: assigned to other"),
            (snapshot("Done", state="CLOSED"), "In progress", {}, "reopen"),
            (snapshot("In review"), "Todo", {}, "downgrading"),
        ]
        for reply, name, flags, message in cases:
            with self.subTest(message=message), self.assertRaisesRegex(helper.Blocked, message):
                run(reply, name=name, **flags)

    def test_explicit_flags_allow_reopen_and_downgrade(self):
        result, _ = run(snapshot("Done", state="CLOSED"), name="Todo", dry_run=True, allow_reopen=True)
        self.assertEqual(result["result"], "dry-run")
        result, _ = run(snapshot("In progress"), name="Backlog", dry_run=True, allow_downgrade=True)
        self.assertEqual(result["result"], "dry-run")

    def test_done_with_open_unmerged_linked_pr_is_blocked_before_writing(self):
        reply = snapshot("In review", prs=((972, "OPEN"),))
        with self.assertRaisesRegex(helper.Blocked, r"linked PR #972 is not merged.*--allow-unmerged"):
            run(reply, name="Done")

    def test_done_is_allowed_with_merged_pr_without_pr_or_explicit_flag(self):
        cases: list[tuple] = [
            ("merged", ((972, "OPEN"), (973, "MERGED")), {}),
            ("no linked pr", (), {}),
            ("allow-unmerged", ((972, "OPEN"),), {"allow_unmerged": True}),
            ("closed unmerged", ((972, "CLOSED"),), {}),
        ]
        for label, prs, flags in cases:
            with self.subTest(label):
                result, api = run(snapshot("In review", prs=prs), name="Done", dry_run=True, **flags)
                self.assertEqual((result["result"], api.call_count), ("dry-run", 1))

    def test_other_closing_status_ignores_open_linked_pr(self):
        result, _ = run(snapshot("In review", prs=((972, "OPEN"),)), name="Not planned", dry_run=True)
        self.assertEqual(result["result"], "dry-run")

    def test_too_many_linked_prs_fail_closed_only_for_guarded_done(self):
        paged = snapshot("In review", more_prs=True)
        with self.assertRaisesRegex(ValueError, "linked pull requests"):
            run(paged, name="Done")
        unguarded = [("Not planned", {}), ("Done", {"allow_unmerged": True}), ("In progress", {})]
        for name, flags in unguarded:
            with self.subTest(name=name, **flags):
                result, _ = run(snapshot("In review", more_prs=True), name=name, dry_run=True, **flags)
                self.assertEqual(result["result"], "dry-run")
        merged_first = snapshot("In review", prs=((972, "OPEN"), (973, "MERGED")), more_prs=True)
        result, _ = run(merged_first, name="Done", dry_run=True)
        self.assertEqual(result["result"], "dry-run")
        result, _ = run(snapshot("Done", state="CLOSED", more_prs=True), name="Done")
        self.assertEqual(result["result"], "unchanged")
        replies: tuple = (snapshot("In review"), {}, snapshot("Not planned", state="CLOSED", more_prs=True))
        result, _ = run(*replies, name="Not planned")
        self.assertEqual(result["result"], "updated")

    def test_done_must_close_and_mismatch_fails_verification(self):
        result, _ = run(snapshot("In review"), {}, snapshot("Done", state="CLOSED"), name="Done")
        self.assertEqual(result["after"], {"state": "CLOSED", "status": "Done"})
        replies: tuple = (snapshot("In review"), {}, snapshot("Done", state="OPEN"))
        with self.assertRaisesRegex(ValueError, "Verification failed"):
            run(*replies, name="Done")

    def test_invalid_target_and_missing_issue_are_rejected(self):
        with patch.object(helper, "graphql") as api, self.assertRaisesRegex(ValueError, "owner/name"):
            helper.set_issue_status("not a repo", 7, "Todo")
        api.assert_not_called()
        missing = {"viewer": {"login": "me"}, "repository": {"issue": None}}
        with self.assertRaisesRegex(ValueError, "not found"):
            run(missing)

    def test_graphql_errors_with_http_200_are_failures(self):
        reply = subprocess.CompletedProcess([], 0, stdout=json.dumps({"errors": [{"message": "no access"}]}))
        with (
            patch.object(github_api.subprocess, "run", return_value=reply),
            self.assertRaisesRegex(ValueError, "no access"),
        ):
            github_api.graphql(helper.MUTATION, {})


ORIGINAL = {"repository": {"issue": {"id": "I_3"}}}
CLOSED_DUPLICATE = snapshot("Duplicate", state="CLOSED", duplicate_of=3)


class DuplicateTests(unittest.TestCase):
    def test_duplicate_closes_with_original_and_verifies_it(self):
        result, api = run(snapshot("In progress"), ORIGINAL, {}, CLOSED_DUPLICATE, name="Duplicate", duplicate_of=3)
        self.assertEqual(result["result"], "updated")
        self.assertEqual(result["after"], {"state": "CLOSED", "status": "Duplicate", "duplicateOf": 3})
        self.assertEqual(api.call_args_list[1].args[1], {"owner": "acme", "repo": "demo", "number": 3})
        self.assertIn("closeIssue", api.call_args_list[2].args[0])
        self.assertEqual(api.call_args_list[2].args[1], {"issue": "I_1", "original": "I_3"})

    def test_missing_original_or_closed_issue_blocks_before_writing(self):
        cases: list[tuple] = [
            (snapshot("In progress"), {}, "needs --duplicate-of"),
            (snapshot("Done", state="CLOSED"), {"duplicate_of": 3}, "already closed"),
        ]
        for reply, flags, message in cases:
            with self.subTest(message=message), self.assertRaisesRegex(helper.Blocked, message):
                run(reply, name="Duplicate", **flags)

    def test_self_reference_and_other_target_are_input_errors_without_writing(self):
        with patch.object(helper, "graphql") as api, self.assertRaisesRegex(ValueError, "differs from --issue"):
            helper.set_issue_status("acme/demo", 7, "Duplicate", duplicate_of=7)
        api.assert_not_called()
        reply = snapshot("In review")
        with self.assertRaisesRegex(ValueError, "only applies to"):
            run(reply, name="Done", duplicate_of=3)

    def test_unknown_original_fails_before_writing(self):
        replies: tuple = (snapshot("Todo"), {"repository": {"issue": None}})
        with self.assertRaisesRegex(ValueError, "acme/demo#3 not found"):
            run(*replies, name="Duplicate", duplicate_of=3, dry_run=True)

    def test_dry_run_resolves_original_without_writing(self):
        result, api = run(snapshot("Todo"), ORIGINAL, name="Duplicate", duplicate_of=3, dry_run=True)
        self.assertEqual((result["result"], api.call_count), ("dry-run", 2))

    def test_other_recorded_original_fails_verification(self):
        replies: tuple = (snapshot("Todo"), ORIGINAL, {}, snapshot("Duplicate", state="CLOSED", duplicate_of=4))
        with self.assertRaisesRegex(ValueError, "Verification failed"):
            run(*replies, name="Duplicate", duplicate_of=3)

    def test_existing_duplicate_is_only_verified(self):
        result, api = run(CLOSED_DUPLICATE, name="Duplicate")
        self.assertEqual((result["result"], result["after"]["duplicateOf"], api.call_count), ("unchanged", 3, 1))
        result, _ = run(CLOSED_DUPLICATE, ORIGINAL, name="Duplicate", duplicate_of=3)
        self.assertEqual(result["result"], "unchanged")

    def test_existing_duplicate_without_or_with_other_original_is_not_confirmed(self):
        other_repo = snapshot("Duplicate", state="CLOSED", duplicate_of=3, original_id="I_elsewhere")
        cases: list[tuple] = [
            ("other number", (CLOSED_DUPLICATE, {"repository": {"issue": {"id": "I_4"}}}), {"duplicate_of": 4}),
            ("same number in other repo", (other_repo, ORIGINAL), {"duplicate_of": 3}),
            ("no recorded original", (snapshot("Duplicate", state="CLOSED"),), {}),
        ]
        for label, replies, flags in cases:
            with self.subTest(label), self.assertRaisesRegex(ValueError, "state differs"):
                run(*replies, name="Duplicate", **flags)


class CliTests(unittest.TestCase):
    def cli(self, *replies, extra=(), status="In progress"):
        argv = ["set_issue_status.py", "--repo", "acme/demo", "--issue", "7", "--status", status, *extra]
        with (
            patch.object(sys, "argv", argv),
            patch.object(helper, "graphql", side_effect=list(replies)),
            patch.object(sys, "stdout", new_callable=io.StringIO) as out,
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
        ):
            code = helper.main()
        return code, out.getvalue(), err.getvalue()

    def test_exit_codes_for_success_blocked_and_failure(self):
        code, out, _ = self.cli(snapshot("Todo"), {}, snapshot("In progress"))
        self.assertEqual((code, json.loads(out)["result"]), (0, "updated"))
        code, out, _ = self.cli(snapshot("Todo", assignees=("other",)))
        self.assertEqual((code, json.loads(out)["result"]), (2, "blocked"))
        code, _, err = self.cli(OSError("gh unavailable"))
        self.assertEqual(code, 1)
        self.assertIn("gh unavailable", err)

    def test_allow_unmerged_flag_reaches_the_guard(self):
        open_pr = snapshot("In review", prs=((972, "OPEN"),))
        code, out, _ = self.cli(open_pr, status="Done")
        self.assertEqual((code, json.loads(out)["result"]), (2, "blocked"))
        self.assertIn("#972", json.loads(out)["reason"])
        code, out, _ = self.cli(open_pr, status="Done", extra=("--dry-run", "--allow-unmerged"))
        self.assertEqual((code, json.loads(out)["result"]), (0, "dry-run"))

    def test_duplicate_of_flag_reaches_the_helper(self):
        code, out, _ = self.cli(snapshot("Todo"), status="Duplicate")
        self.assertEqual(
            (code, json.loads(out)["reason"]), (2, "blocked-status: Duplicate needs --duplicate-of <issue>")
        )
        code, out, _ = self.cli(
            snapshot("Todo"), ORIGINAL, status="Duplicate", extra=("--dry-run", "--duplicate-of", "3")
        )
        self.assertEqual((code, json.loads(out)["result"]), (0, "dry-run"))


if __name__ == "__main__":
    unittest.main()
