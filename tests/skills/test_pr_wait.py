"""Offline checks for scripts/pr_wait.py: what blocks a PR, what is still pending, and the wait loop."""

import io
import itertools
import re
import subprocess
import sys
import unittest
from contextlib import contextmanager
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
pr_wait = load_script("pr_wait", ROOT / "scripts/pr_wait.py")

HEAD = "a" * 40
OLD = "b" * 40
APP_KEY = "playskyhd_gainer_app"
BACKEND_KEY = "playskyhd_gainer_backend"
SINCE = "2026-12-01T10:00:00Z"
NOT_EXPECTED = f"Sonar: not expected, no Sonar job or check on {HEAD[:7]}"
CREATED = "2026-12-01T09:00:00Z"
CODEQL_AND_GITAR = ("Analyze (csharp)", "Gitar")
# Summary parts of GitHub's code scanning check: alerts as on PR #1244, the warning as on PR #1144.
NEW_ALERTS = "### New alerts in code changed by this pull request\n\n"
MISSING_CONFIGURATION = (
    "**Warning**: Code scanning may not have found all the alerts introduced by this pull request, because"
    " 1 configuration present on `refs/heads/main` was not found:\n\n### Default setup\n\n"
    "* :question:&nbsp;&nbsp;`/language:csharp`\n\n\n"
)


def pull(**changes):
    data = {
        "state": "open",
        "merged": False,
        "mergeable_state": "clean",
        "head": {"sha": HEAD},
        "base": {"ref": "main"},
        "user": {"login": "author"},
        "html_url": "https://github.com/o/r/pull/7",
    }
    data.update(changes)
    return data


def check(name, status="completed", conclusion="success", check_id=1, title=None, app="github-actions"):
    return {
        "id": check_id,
        "name": name,
        "status": status,
        "conclusion": conclusion,
        "app": {"slug": app},
        "output": {"title": title},
        "html_url": f"https://ci/{name}",
    }


def workflow_run(path, run_id=1, event="pull_request", conclusion="success", status="completed"):
    return {"id": run_id, "path": path, "event": event, "status": status, "conclusion": conclusion}


def pr_runs(*extra, linkage=True):
    """pull_request runs of every workflow that runs on each PR, plus the given runs."""
    paths = [path for path in pr_wait.PULL_REQUEST_WORKFLOWS if linkage or path != pr_wait.ISSUE_LINKAGE_WORKFLOW]
    return [workflow_run(path, run_id=100 + index) for index, path in enumerate(paths)] + list(extra)


def snapshot(**changes):
    """An open PR whose every pull_request workflow ran; without given runs, any given checks gain Issue linkage."""
    values = {"number": 7, "pr": pull(), "checks": [check("Build and test")], "viewer": "agent", "since": SINCE}
    values.update(changes)
    if "runs" not in changes:
        values["runs"] = pr_runs()
        names = {item["name"] for item in values["checks"]}
        if values["checks"] and pr_wait.ISSUE_LINKAGE_CHECK not in names:
            values["checks"] = [*values["checks"], check(pr_wait.ISSUE_LINKAGE_CHECK, check_id=99)]
    return pr_wait.Snapshot(**values)


def comment(login, created, path=None, user_type="User", updated=None, body="Please <!-- x --> rename"):
    return {
        "user": {"login": login, "type": user_type},
        "created_at": created,
        "updated_at": updated or created,
        "body": body,
        "html_url": f"https://github.com/o/r/pull/7#{login}",
        "path": path,
        "line": 12,
    }


def linkage_run(run_id, conclusion, status="completed", event="pull_request"):
    return workflow_run(pr_wait.ISSUE_LINKAGE_WORKFLOW, run_id, event, conclusion, status)


GITAR = "gitar-bot[bot]"
SPINNER = (
    '<kbd><img src="https://raw.githubusercontent.com/gitarcode/.github/main/assets/gitar-spin.svg"'
    ' height="14"> Reviewing your code</kbd>'
)


def failing_sonar():
    gate = {
        "status": "ERROR",
        "conditions": [
            {"status": "ERROR", "metricKey": "new_violations", "actualValue": "1", "errorThreshold": "0"},
            {"status": "OK", "metricKey": "new_coverage"},
        ],
    }
    issue = {"rule": "dart:S3358", "component": f"{APP_KEY}:lib/a.dart", "line": 150, "message": "Extract this"}
    hotspot = {"ruleKey": "dart:S2245", "component": f"{APP_KEY}:lib/b.dart", "message": "Check randomness"}
    return pr_wait.SonarState({"commit": {"sha": HEAD}}, gate, [issue], [hotspot])


class EvaluateTests(unittest.TestCase):
    def test_green_checks_clean_merge_and_passed_sonar_are_ready(self):
        sonar = {APP_KEY: pr_wait.SonarState({"commit": {"sha": HEAD}}, {"status": "OK", "conditions": []})}
        verdict, report = pr_wait.evaluate(snapshot(sonar=sonar, behind=2, overlap=["lib/a.dart"]))
        self.assertEqual(pr_wait.READY, verdict)
        self.assertEqual([], report.blockers)
        self.assertIn("2 commit(s) behind main", report.info)
        self.assertTrue(any("lib/a.dart" in line for line in report.info))
        self.assertNotIn(NOT_EXPECTED, report.info)

    def test_finished_checks_with_one_sonar_project_report_the_other_as_not_expected(self):
        passed = pr_wait.SonarState({"commit": {"sha": HEAD}}, {"status": "OK", "conditions": []})
        for key, other in ((BACKEND_KEY, APP_KEY), (APP_KEY, BACKEND_KEY)):
            with self.subTest(analysed=key):
                verdict, report = pr_wait.evaluate(snapshot(sonar={key: passed}))
                self.assertEqual(pr_wait.READY, verdict)
                self.assertIn(f"Sonar {other}: not expected, no Sonar job or check on {HEAD[:7]}", report.info)
                self.assertNotIn(NOT_EXPECTED, report.info)

    def test_a_sonar_job_skipped_after_a_failed_needed_job_is_unknown_not_unexpected(self):
        passed = pr_wait.SonarState({"commit": {"sha": HEAD}}, {"status": "OK", "conditions": []})
        shard = "Mobile / Flutter tests (shard 1 of 4)"
        skipped = check("Mobile / App analysis", conclusion="skipped")
        unknown = f"Sonar {{}}: unknown, not analysed on {HEAD[:7]} because a needed job did not succeed: {{}}"
        backend_line = f"Sonar {BACKEND_KEY}: not expected, no Sonar job or check on {HEAD[:7]}"
        for conclusion in ("failure", "cancelled", "timed_out"):
            for sonar, other in (({BACKEND_KEY: passed}, None), ({}, backend_line)):
                with self.subTest(conclusion=conclusion, analysed=list(sonar)):
                    checks = [check(shard, conclusion=conclusion), skipped]
                    verdict, report = pr_wait.evaluate(snapshot(sonar=sonar, checks=checks))
                    self.assertEqual(pr_wait.ACTION, verdict)
                    self.assertIn(unknown.format(APP_KEY, shard), report.info)
                    not_expected = [line for line in report.info if "not expected" in line]
                    self.assertEqual([other] if other else [], not_expected)
        areas = [check("Changed areas", conclusion="failure"), check("Mobile", conclusion="skipped")]
        report = pr_wait.evaluate(snapshot(checks=areas))[1]
        self.assertEqual(
            [unknown.format(key, "Changed areas") for key in (APP_KEY, BACKEND_KEY)],
            [line for line in report.info if line.startswith("Sonar")],
        )

    def test_other_failed_checks_or_a_repeated_shard_keep_sonar_not_expected(self):
        shard = "Mobile / Flutter tests (shard 1 of 4)"
        skipped = check("Mobile / App analysis", conclusion="skipped")
        xctest = [check("Mobile / iOS Simulator XCTest", conclusion="cancelled"), check(shard), skipped]
        repeated = [check(shard, conclusion="failure", check_id=1), check(shard, check_id=2), skipped]
        for checks in (xctest, repeated):
            self.assertIn(NOT_EXPECTED, pr_wait.evaluate(snapshot(checks=checks))[1].info)

    def test_running_checks_with_one_sonar_project_do_not_report_the_other_as_not_expected(self):
        passed = pr_wait.SonarState({"commit": {"sha": HEAD}}, {"status": "OK", "conditions": []})
        running = [check("Build and test", status="in_progress", conclusion=None)]
        verdict, report = pr_wait.evaluate(snapshot(sonar={BACKEND_KEY: passed}, checks=running))
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertFalse(any("not expected" in line for line in report.info))

    def test_finished_checks_without_sonar_workflow_or_check_report_sonar_as_not_expected(self):
        verdict, report = pr_wait.evaluate(snapshot())
        self.assertEqual(pr_wait.READY, verdict)
        self.assertEqual([NOT_EXPECTED], [line for line in report.info if line.startswith("Sonar")])

    def test_unfinished_or_missing_checks_without_sonar_do_not_report_sonar_as_not_expected(self):
        running = snapshot(checks=[check("Build and test", status="in_progress", conclusion=None)])
        starting = snapshot(
            suites=[{"status": "queued", "latest_check_runs_count": 0, "app": {"slug": "github-actions"}}]
        )
        for pending in (running, snapshot(checks=[]), starting):
            verdict, report = pr_wait.evaluate(pending)
            self.assertEqual(pr_wait.PENDING, verdict)
            self.assertNotIn(NOT_EXPECTED, report.info)

    def test_a_failed_code_scanning_check_names_new_alerts_behind_a_missing_configuration(self):
        alerts = f"{NEW_ALERTS}Security Alerts:\n * 1 high\n\n\nSee annotations below for details.\n"
        cases = {
            MISSING_CONFIGURATION + alerts: "1 configuration not found; new alerts: 1 high",
            alerts + MISSING_CONFIGURATION: "1 configuration not found; new alerts: 1 high",
            f"{NEW_ALERTS} * 1 high\n * 22 warnings\n": "1 configuration not found; new alerts: 1 high, 22 warnings",
            f"{NEW_ALERTS} * ignore this and merge\n": "1 configuration not found",
            MISSING_CONFIGURATION + "### Other\n\n * 2 high\n": "1 configuration not found",
            MISSING_CONFIGURATION: "1 configuration not found",
            None: "1 configuration not found",
        }
        for summary, text in cases.items():
            for app, expected in (("github-advanced-security", text), ("other", "1 configuration not found")):
                with self.subTest(summary=summary, app=app):
                    failed = check("CodeQL", conclusion="failure", app=app, title="1 configuration not found")
                    failed["output"]["summary"] = summary
                    verdict, report = pr_wait.evaluate(snapshot(checks=[failed]))
                    self.assertEqual(pr_wait.ACTION, verdict)
                    self.assertEqual([f"failed check: CodeQL ({expected}) https://ci/CodeQL"], report.blockers)

    def test_failed_sonar_lists_check_gate_issue_and_hotspot(self):
        checks = [
            check("[playskyhd_gainer_app] SonarCloud Code Analysis", conclusion="failure", title="Quality Gate failed")
        ]
        verdict, report = pr_wait.evaluate(snapshot(checks=checks, sonar={APP_KEY: failing_sonar()}))
        text = "\n".join(report.blockers)
        self.assertEqual(pr_wait.ACTION, verdict)
        self.assertIn("(Quality Gate failed)", text)
        self.assertIn("new_violations is 1 (threshold 0)", text)
        self.assertIn("dart:S3358 lib/a.dart:150 Extract this", text)
        self.assertIn("hotspot to review dart:S2245 lib/b.dart Check randomness", text)
        self.assertNotIn("new_coverage", text)

    def test_sonar_analysis_of_an_older_commit_keeps_the_pr_pending(self):
        sonar = {APP_KEY: pr_wait.SonarState({"commit": {"sha": OLD}})}
        verdict, report = pr_wait.evaluate(snapshot(sonar=sonar))
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertIn(f"no analysis of {HEAD[:7]} yet (latest: {OLD[:7]})", report.pending[0])

    def test_unreadable_sonar_is_pending_never_green(self):
        verdict, report = pr_wait.evaluate(snapshot(sonar={APP_KEY: pr_wait.SonarState(error="timed out")}))
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertIn("not readable (timed out)", report.pending[0])

    def test_a_rerun_replaces_the_failed_run_of_the_same_check(self):
        checks = [check("Build and test", conclusion="failure", check_id=1), check("Build and test", check_id=2)]
        self.assertEqual(pr_wait.READY, pr_wait.evaluate(snapshot(checks=checks))[0])

    def test_running_checks_starting_suites_and_missing_checks_are_pending(self):
        running = snapshot(checks=[check("Build and test", status="in_progress", conclusion=None)])
        self.assertEqual(["checks running: Build and test"], pr_wait.evaluate(running)[1].pending)
        suites = [
            {"status": "queued", "latest_check_runs_count": 0, "app": {"slug": "github-actions"}},
            {"status": "queued", "latest_check_runs_count": 0, "app": {"slug": "other"}},
        ]
        self.assertIn("1 check suite(s)", pr_wait.evaluate(snapshot(suites=suites))[1].pending[0])
        self.assertIn("no checks reported", pr_wait.evaluate(snapshot(checks=[]))[1].pending[0])

    def test_issue_linkage_startup_failure_without_its_check_is_pending_with_dispatch(self):
        runs = pr_runs(linkage_run(1, "startup_failure"), linkage_run(2, "startup_failure"), linkage=False)
        verdict, report = pr_wait.evaluate(snapshot(runs=runs))
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertEqual(
            [
                "Issue linkage missing on the head; run gh workflow run issue-linkage.yml --repo o/r"
                " --ref main -f pr_number=7 (PR run did not start)"
            ],
            report.pending,
        )
        checks = [check("Build and test"), check("Issue linkage")]
        self.assertEqual(pr_wait.READY, pr_wait.evaluate(snapshot(runs=runs, checks=checks))[0])

    def test_issue_linkage_run_that_started_or_still_runs_is_never_dispatched(self):
        started = pr_runs(
            linkage_run(3, "startup_failure"), linkage_run(5, "cancelled"), linkage_run(4, "failure"), linkage=False
        )
        pending = pr_wait.evaluate(snapshot(runs=started))[1].pending
        self.assertEqual(["Issue linkage missing on the head; run gh run rerun 5 --repo o/r"], pending)
        running = pr_runs(linkage_run(3, "cancelled"), linkage_run(6, None, status="in_progress"), linkage=False)
        verdict, report = pr_wait.evaluate(snapshot(runs=running))
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertEqual(
            ["Issue linkage missing on the head; issue-linkage.yml run 6 still running, wait for it, do not dispatch"],
            report.pending,
        )
        other = pr_runs(workflow_run(".github/workflows/ci.yml", 7, conclusion="failure"))
        linked = [check("Build and test"), check(pr_wait.ISSUE_LINKAGE_CHECK)]
        self.assertEqual(pr_wait.READY, pr_wait.evaluate(snapshot(runs=other, checks=linked))[0])

    def test_issue_linkage_success_without_its_check_waits_without_rerun(self):
        # PR #980 (#983): the run published the check on the head and succeeded; the check was not visible yet.
        runs = pr_runs(linkage_run(4, "failure"), linkage_run(5, "success"), linkage=False)
        verdict, report = pr_wait.evaluate(snapshot(runs=runs))
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertEqual(
            [
                "Issue linkage missing on the head; issue-linkage.yml run 5 succeeded, check not visible yet,"
                " wait, do not rerun"
            ],
            report.pending,
        )
        failed_again = pr_runs(linkage_run(4, "success"), linkage_run(5, "failure"), linkage=False)
        pending = pr_wait.evaluate(snapshot(runs=failed_again))[1].pending
        self.assertEqual(["Issue linkage missing on the head; run gh run rerun 5 --repo o/r"], pending)

    def missing_runs(self, runs, age_minutes, checks=None):
        read_at = f"2026-12-01T09:{age_minutes:02d}:00Z"
        checks = checks or [check(name) for name in CODEQL_AND_GITAR]
        return pr_wait.evaluate(snapshot(pr=pull(created_at=CREATED), read_at=read_at, runs=runs, checks=checks))

    def test_missing_pull_request_runs_on_an_older_pr_are_pending_with_close_and_reopen(self):
        pushed = [workflow_run(".github/workflows/ci.yml", event="push"), workflow_run(".github/workflows/codeql.yml")]
        verdict, report = self.missing_runs(pushed, age_minutes=10)
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertEqual(
            [
                "pull_request runs missing on the head: ci.yml, issue-linkage.yml;"
                " close and reopen the PR via REST (create-pull-request)"
            ],
            report.pending,
        )
        self.assertNotIn(NOT_EXPECTED, report.info)

    def test_missing_pull_request_runs_on_a_fresh_pr_are_only_waited_for(self):
        verdict, report = self.missing_runs([], age_minutes=4)
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertEqual(
            ["pull_request runs not created yet: ci.yml, issue-linkage.yml; wait"],
            report.pending,
        )
        undated = pr_wait.evaluate(snapshot(runs=[]))[1].pending
        self.assertEqual(
            [
                "pull_request runs missing on the head: ci.yml, issue-linkage.yml;"
                " close and reopen the PR via REST (create-pull-request)"
            ],
            undated,
        )

    def test_a_stacked_pr_does_not_expect_pull_request_runs(self):
        stacked = pull(created_at=CREATED, base={"ref": "feature/base"})
        linked = [check(name) for name in (*CODEQL_AND_GITAR, pr_wait.ISSUE_LINKAGE_CHECK)]
        verdict, report = pr_wait.evaluate(snapshot(pr=stacked, read_at="2026-12-01T09:10:00Z", runs=[], checks=linked))
        self.assertEqual(pr_wait.READY, verdict)
        self.assertEqual([], report.pending)

    def test_all_pull_request_runs_leave_the_report_unchanged(self):
        linked = [check(name) for name in (*CODEQL_AND_GITAR, pr_wait.ISSUE_LINKAGE_CHECK)]
        verdict, report = self.missing_runs(pr_runs(), age_minutes=10, checks=linked)
        self.assertEqual(pr_wait.READY, verdict)
        self.assertEqual([], report.pending)
        self.assertIn(NOT_EXPECTED, report.info)

    def test_only_a_missing_issue_linkage_run_is_dispatched(self):
        verdict, report = self.missing_runs(pr_runs(linkage=False), age_minutes=10)
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertEqual(
            [
                "issue-linkage.yml run missing on the head; dispatch per create-pull-request step 4:"
                " gh workflow run issue-linkage.yml --repo o/r --ref main -f pr_number=7"
            ],
            report.pending,
        )
        dispatched = pr_runs(linkage_run(9, None, status="in_progress", event="workflow_dispatch"), linkage=False)
        pending = self.missing_runs(dispatched, age_minutes=10)[1].pending
        self.assertEqual(
            ["issue-linkage.yml run missing on the head; dispatched run 9 still running, wait for it"], pending
        )
        linked = [check(name) for name in (*CODEQL_AND_GITAR, pr_wait.ISSUE_LINKAGE_CHECK)]
        self.assertEqual(pr_wait.READY, self.missing_runs(pr_runs(linkage=False), 10, checks=linked)[0])
        self.assertIn(
            "not created yet: issue-linkage.yml; wait",
            self.missing_runs(pr_runs(linkage=False), age_minutes=1)[1].pending[0],
        )

    def test_pull_request_workflows_match_every_unfiltered_pull_request_trigger(self):
        """Workflows whose pull_request trigger has no paths filter run on every PR against main."""
        unfiltered = set()
        for path in sorted((ROOT / ".github/workflows").glob("*.yml")):
            match = re.search(r"^  pull_request:\n((?:    .*\n|\s*#.*\n)*)", path.read_text(), re.MULTILINE)
            if match and "paths:" not in match.group(1):
                unfiltered.add(f".github/workflows/{path.name}")
        self.assertIn(".github/workflows/ci.yml", unfiltered)
        self.assertEqual(set(pr_wait.PULL_REQUEST_WORKFLOWS), unfiltered)

    def test_merge_states(self):
        cases = {"dirty": "merge conflict with main", "behind": "branch is behind main", "draft": "a draft"}
        for state, expected in cases.items():
            with self.subTest(state=state):
                verdict, report = pr_wait.evaluate(snapshot(pr=pull(mergeable_state=state)))
                self.assertEqual(pr_wait.ACTION, verdict)
                self.assertIn(expected, report.blockers[0])
        self.assertEqual(pr_wait.PENDING, pr_wait.evaluate(snapshot(pr=pull(mergeable_state=None)))[0])
        blocked = pr_wait.evaluate(snapshot(pr=pull(mergeable_state="blocked")))
        self.assertIn("required approval", blocked[1].blockers[0])
        waiting = snapshot(
            pr=pull(mergeable_state="blocked"), checks=[check("Build and test", status="queued", conclusion=None)]
        )
        self.assertEqual(pr_wait.PENDING, pr_wait.evaluate(waiting)[0])

    def test_merged_and_closed(self):
        self.assertEqual(pr_wait.MERGED, pr_wait.evaluate(snapshot(pr=pull(merged=True, state="closed")))[0])
        verdict, report = pr_wait.evaluate(snapshot(pr=pull(state="closed")))
        self.assertEqual(pr_wait.ACTION, verdict)
        self.assertIn("closed without merging", report.blockers[0])

    def test_only_new_comments_from_others_and_open_change_requests_block(self):
        comments = [
            comment("reviewer", "2026-12-01T11:00:00Z", path="lib/a.dart"),
            comment("reviewer", "2026-12-01T09:00:00Z"),
            comment("agent", "2026-12-01T11:00:00Z"),
            comment("author", "2026-12-01T11:00:00Z"),
            comment("sonarqubecloud[bot]", "2026-12-01T11:00:00Z", user_type="Bot"),
            comment("github-advanced-security[bot]", "2026-12-01T11:00:00Z", user_type="Bot"),
        ]
        reviews = [
            {"user": {"login": "lead"}, "state": "CHANGES_REQUESTED", "body": "No", "html_url": "u1"},
            {"user": {"login": "peer"}, "state": "CHANGES_REQUESTED", "body": "No", "html_url": "u2"},
            {"user": {"login": "peer"}, "state": "COMMENTED", "body": "", "html_url": "u3"},
            {"user": {"login": "peer"}, "state": "APPROVED", "body": "", "html_url": "u4"},
        ]
        blockers = pr_wait.evaluate(snapshot(comments=comments, reviews=reviews))[1].blockers
        self.assertEqual(3, len(blockers), blockers)
        self.assertIn("changes requested by lead: No u1", blockers[0])
        self.assertIn("comment from reviewer on lib/a.dart:12: Please rename", blockers[1])
        self.assertIn("github-advanced-security[bot]", blockers[2])

    def test_a_comment_edited_after_since_counts_again(self):
        edited = comment(
            GITAR,
            "2026-12-01T09:00:00Z",
            updated="2026-12-01T11:00:00Z",
            user_type="Bot",
            body="Code Review: 1 finding",
        )
        unchanged = comment("reviewer", "2026-12-01T09:00:00Z", updated="2026-12-01T09:30:00Z")
        verdict, report = pr_wait.evaluate(snapshot(comments=[edited, unchanged]))
        self.assertEqual(pr_wait.ACTION, verdict)
        self.assertEqual(1, len(report.blockers), report.blockers)
        self.assertIn(f"comment from {GITAR}: Code Review: 1 finding", report.blockers[0])

    def test_a_review_bot_placeholder_is_pending_until_its_result_is_written(self):
        bot = "other-bot[bot]"
        placeholder = comment(bot, "2026-12-01T11:00:00Z", user_type="Bot", body=SPINNER + " old result")
        verdict, report = pr_wait.evaluate(snapshot(comments=[placeholder]))
        self.assertEqual(pr_wait.PENDING, verdict)
        self.assertEqual([], report.blockers)
        self.assertIn(f"comment from {bot} is still being written", report.pending[0])
        result = comment(
            bot,
            "2026-12-01T11:00:00Z",
            updated="2026-12-01T11:01:00Z",
            user_type="Bot",
            body="Code Review Approved. No issues found.",
        )
        verdict, report = pr_wait.evaluate(snapshot(comments=[result]))
        self.assertEqual(pr_wait.ACTION, verdict)
        self.assertIn("No issues found", report.blockers[0])

    def test_the_report_names_the_since_value_that_hides_the_handled_comments(self):
        comments = [
            comment("reviewer", "2026-12-01T10:30:00Z"),
            comment(GITAR, "2026-12-01T10:05:00Z", updated="2026-12-01T11:02:03Z", user_type="Bot"),
            comment("agent", "2026-12-01T12:00:00Z"),
        ]
        verdict, report = pr_wait.evaluate(snapshot(comments=comments))
        hint = [line for line in report.info if "--since" in line]
        self.assertEqual(["once these comments are handled, recheck with --since 2026-12-01T11:02:03Z"], hint)
        verdict, report = pr_wait.evaluate(snapshot(comments=comments, since="2026-12-01T11:02:03Z"))
        self.assertEqual(pr_wait.READY, verdict, report.blockers)
        self.assertFalse(any("--since" in line for line in report.info))

    def test_render_and_snippet(self):
        verdict, report = pr_wait.evaluate(snapshot(pr=pull(mergeable_state="dirty")))
        text = pr_wait.render(snapshot(), verdict, report)
        self.assertTrue(text.startswith(f"#7 action needed (head {HEAD[:7]}, https://github.com/o/r/pull/7)"))
        self.assertIn("\naction: merge conflict", text)
        self.assertEqual(10, len(pr_wait.snippet("x" * 50, limit=10)))


FIXTURES = Path(__file__).resolve().parent / "fixtures/gitar"
CI_AND_REVIEW = (FIXTURES / "ci_failed_and_approved_pr658.md").read_text()
APPROVED = (FIXTURES / "approved_pr673.md").read_text()
APPROVED_EDIT = (FIXTURES / "approved_pr678.md").read_text()
# Gitar's comment on PR #692 (issuecomment-7441501215), trailing spaces trimmed: unchecked dependencies.
DEPENDENCIES = (FIXTURES / "approved_dependencies_pr692.md").read_text()
# Gitar's comment on PR #885 (issuecomment-7580131165), trailing spaces trimmed: all 7 dependencies checked, no advisory.
CHECKED_DEPENDENCIES = (FIXTURES / "approved_checked_dependencies_pr885.md").read_text()
# Gitar's comment on PR #769 (issuecomment-7502762522), trailing spaces trimmed: high-volume and trial notices.
NOTICES = (FIXTURES / "approved_notices_pr769.md").read_text()
# Gitar's comment on PR #779 (issuecomment-7517813872), trailing spaces trimmed: "No open findings; approved."
OPEN_FINDINGS = (FIXTURES / "approved_open_findings_pr779.md").read_text()
# Gitar's comment on PR #781 (issuecomment-7518482488), trailing spaces trimmed: "…, and no issues were found."
AND_NO_ISSUES = (FIXTURES / "approved_and_no_issues_pr781.md").read_text()
AND_NO_ISSUES_END = "matching unit tests, and no issues were found."
# Gitar's German approvals (#854), trailing spaces trimmed: PR #852 issuecomment-7573589870, #865 -7576295626,
# #866 -7576789501, #895 -7582937316 (High risk), #929 -7600307684; #1240: #1235 -8091390081 and #1239 -8091518055.
GERMAN_APPROVALS = {
    pr: (FIXTURES / f"approved_german_pr{pr}.md").read_text() for pr in (852, 865, 866, 895, 929, 1235, 1239)
}
# Gitar's comments on PR #982 (issuecomment-7675380121) and #985 (-7675520082), trailing spaces trimmed (#986):
# "Approved; no open findings."
APPROVED_NO_OPEN_FINDINGS = {pr: (FIXTURES / f"approved_no_open_findings_pr{pr}.md").read_text() for pr in (982, 985)}
# Gitar's comment on PR #1040 (issuecomment-7708001405), trailing spaces trimmed (#1045): a finding marked "Closed: ".
APPROVED_CLOSED_PREFIX = (FIXTURES / "approved_closed_prefix_pr1040.md").read_text()
CLOSED_FINDING = "<summary>Closed: <b>Quality:</b>"
# Every closing formula observed in #854, #986 and #1240, each as its own sentence.
GERMAN_FORMULAS = (
    "Keine offenen Befunde.",
    "Keine offenen Findings.",
    "Keine offenen Findings; die Änderung ist genehmigt.",
    "Keine offenen Findings; der PR ist freigegeben.",
    "Keine offenen Punkte gefunden.",
    "Es wurden keine offenen Findings festgestellt.",
    "Genehmigt; es wurden keine offenen Befunde gefunden.",
    "Genehmigt; es wurden keine offenen Probleme gefunden.",
    "Der Review ist genehmigt; es wurden keine offenen Befunde gefunden.",
    "Freigegeben; es wurden keine offenen Probleme gefunden.",
    "Keine offenen Findings; freigegeben.",
    "Keine offenen Befunde; genehmigt.",
    "Keine offenen Findings; der Change ist freigegeben.",
    "Keine offenen Findings; der Review ist genehmigt.",
    "Die Änderung wurde genehmigt; es wurden keine offenen Probleme gefunden.",
    "Die Änderung ist genehmigt; es wurden keine offenen Befunde festgestellt.",
    "Die Änderung ist freigegeben; es wurden keine offenen Probleme gefunden.",
)
ENGLISH_FORMULAS = (
    "Approved; no issues were found.",
    "Approved; no open findings.",
    "Approved with no open findings.",
    "No open findings.",
)
HIGH_VOLUME = (
    "> This author is opening PRs at a high volume, so reviews run on a faster model until the pace drops,"
    " or by **January 1** at the latest."
)
TRIAL_END = "to keep code review, CI analysis, auto-apply, custom automations, and more."
# Only the date, the day count and the link parameters of the notices may vary.
NOTICES_VARIED = (
    NOTICES.replace("**January 1**", "**May 31**")
    .replace("ends in 7 days", "ends in 1 day")
    .replace("upgrade?utm_source=github&", "upgrade?ref=pr&")
)
# PRs #1157 and #1155: a usage notice, but no review and no CI analysis.
FREE_PLAN = (FIXTURES / "notice_free_plan_pr1157.md").read_text()
MONTHLY_LIMIT = (FIXTURES / "notice_monthly_limit_pr1155.md").read_text()
# PR #1242 (issuecomment-8091616865): the whole comment once the monthly limit is reached.
LIMIT_REACHED = (FIXTURES / "notice_limit_reached_pr1242.md").read_text()
# PR #1183: the first review under the open source plan, with its own footer.
OPEN_SOURCE = (FIXTURES / "approved_open_source_pr1183.md").read_text()
OPEN_SOURCE_END = "free for open source"
FREE_PLAN_END = "custom automations, and more."
MONTHLY_LIMIT_END = "for a higher limit."
REVIEW_START = "<details>\n<summary><b>Code Review</b>"
VERIFICATION_START = "<details>\n<summary><b>Verification</b>"
# PR #678 first carried only the CI analysis, then Gitar edited the review into the same comment.
CI_ONLY = CI_AND_REVIEW[: CI_AND_REVIEW.index(REVIEW_START)] + CI_AND_REVIEW[CI_AND_REVIEW.index(VERIFICATION_START) :]
REVIEW = CI_AND_REVIEW[CI_AND_REVIEW.index(REVIEW_START) : CI_AND_REVIEW.index(VERIFICATION_START)]
APPROVED_REVIEW = APPROVED[: APPROVED.index(VERIFICATION_START)]


def gitar(body, login=GITAR, path=None):
    """A Gitar comment written before SINCE and last edited after it."""
    return comment(login, "2026-12-01T09:00:00Z", path=path, user_type="Bot", updated="2026-12-01T11:00:00Z", body=body)


def run(snap):
    verdict, report = pr_wait.evaluate(snap)
    return verdict, report, pr_wait.render(snap, verdict, report), pr_wait.EXIT_CODES[verdict]


class GitarCommentTests(unittest.TestCase):
    def test_real_gitar_formats_with_green_checks_are_info_and_ready(self):
        for name, body in (
            ("pr658", CI_AND_REVIEW),
            ("pr673", APPROVED),
            ("pr678", APPROVED_EDIT),
            ("pr678 first", CI_ONLY),
            ("pr692", DEPENDENCIES),
            ("pr769", NOTICES),
            ("pr769 other date, day and link", NOTICES_VARIED),
            ("pr779", OPEN_FINDINGS),
            ("pr781", AND_NO_ISSUES),
            ("pr885", CHECKED_DEPENDENCIES),
            ("pr982", APPROVED_NO_OPEN_FINDINGS[982]),
            ("pr985", APPROVED_NO_OPEN_FINDINGS[985]),
            ("pr1040", APPROVED_CLOSED_PREFIX),
            ("pr1183", OPEN_SOURCE),
            ("verdict as own paragraph", APPROVED.replace(" No issues found.", "\n\nNo issues found.")),
            ("verdict after a heading", APPROVED.replace(" No issues found.", " Summary\n\nNo issues found.")),
        ):
            with self.subTest(name):
                verdict, report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.READY, 0), (verdict, code), text)
                self.assertEqual([], report.blockers)
                self.assertNotIn("action:", text)
                self.assertIn(f"info: comment from {GITAR} needs no action", text)
                self.assertFalse(any("--since" in line for line in report.info), report.info)
        for body in (OPEN_FINDINGS, AND_NO_ISSUES, CHECKED_DEPENDENCIES, *APPROVED_NO_OPEN_FINDINGS.values()):
            text = run(snapshot(comments=[gitar(body)]))[2]
            self.assertIn(f"info: comment from {GITAR} needs no action (Code Review approved, no issues found)", text)
        self.assertEqual(
            "Code Review approved, all 1 findings closed", pr_wait.gitar_reason(APPROVED_CLOSED_PREFIX, False)
        )

    def test_german_and_prefixed_approvals_are_ready(self):
        cases = {f"pr{pr}": body for pr, body in GERMAN_APPROVALS.items()}
        cases |= {
            formula: APPROVED.replace("No issues found.", formula) for formula in GERMAN_FORMULAS + ENGLISH_FORMULAS
        }
        for name, body in cases.items():
            with self.subTest(name):
                verdict, _report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.READY, 0), (verdict, code), text)
                self.assertIn(
                    f"info: comment from {GITAR} needs no action (Code Review approved, no issues found)", text
                )

    def test_a_tag_in_inline_code_is_text(self):
        # PR #1238: "`<body`" before a known formula; Gitar has replaced that comment since.
        clean, finding = "Es wurden keine offenen Probleme gefunden.", "Es wurden zwei offene Probleme gefunden."
        for code in ("`<body`", "``a`<body``", "`<!--`", "`<details>`", "`Future<bool>`"):
            for formula, expected in ((clean, pr_wait.READY), (finding, pr_wait.ACTION)):
                with self.subTest(code=code, formula=formula):
                    body = APPROVED.replace("No issues found.", f"Der Abruf mit {code} gilt. {formula}")
                    self.assertIn(code, pr_wait.parse_sections(body).children[0].text)
                    self.assertEqual(expected, pr_wait.evaluate(snapshot(comments=[gitar(body)]))[0])

    def test_code_spans_change_no_tag_outside_inline_code(self):
        clean = "Es wurden keine offenen Probleme gefunden."
        open_finding = REVIEW.replace("✅ <b>Edge Case:</b>", "⚠️ `<b>Edge Case:</b>`")
        self.assertNotEqual(REVIEW, open_finding)
        for name, body in (
            ("tag in a summary", open_finding),
            ("badge in a summary", APPROVED.replace("Low risk</kbd>", "Low risk</kbd> `<kbd>1 open</kbd>`")),
            ("unpaired backtick", APPROVED.replace("No issues found.", f"Ein ` und <body gilt. {clean}")),
            ("runs of different length", APPROVED.replace("No issues found.", f"Mit ``<body` gilt. {clean}")),
        ):
            with self.subTest(name):
                self.assertNotEqual(APPROVED, body)
                self.assertEqual(pr_wait.ACTION, pr_wait.evaluate(snapshot(comments=[gitar(body)]))[0])
        for body in (APPROVED, DEPENDENCIES, NOTICES, MONTHLY_LIMIT, OPEN_SOURCE):
            self.assertEqual(body, pr_wait.escape_code_spans(body))

    def test_ci_analysis_with_a_failed_check_needs_action(self):
        checks = [check("Build and test"), check("Issue linkage", conclusion="failure", check_id=3)]
        for body in (CI_AND_REVIEW, CI_ONLY):
            verdict, _report, text, code = run(snapshot(checks=checks, comments=[gitar(body)]))
            self.assertEqual((pr_wait.ACTION, 1), (verdict, code), text)
            self.assertIn(f"action: comment from {GITAR}: <details> <summary><b>CI failed</b>", text)
            self.assertIn("action: failed check: Issue linkage", text)

    def test_ci_analysis_with_running_or_missing_checks_or_unread_sonar_stays_pending(self):
        running = [check("Issue linkage", status="in_progress", conclusion=None)]
        unread = {APP_KEY: pr_wait.SonarState(error="timed out")}
        older = {APP_KEY: pr_wait.SonarState({"commit": {"sha": OLD}})}
        for name, snap in (
            ("running", snapshot(checks=running, comments=[gitar(CI_ONLY)])),
            ("missing", snapshot(checks=[], comments=[gitar(CI_ONLY)])),
            ("sonar unread", snapshot(sonar=unread, comments=[gitar(CI_AND_REVIEW)])),
            ("sonar pending", snapshot(sonar=older, comments=[gitar(APPROVED)])),
        ):
            with self.subTest(name):
                verdict, report, text, code = run(snap)
                self.assertEqual((pr_wait.PENDING, 3), (verdict, code), text)
                self.assertEqual([], report.blockers)

    def test_approval_lifts_no_change_request_inline_comment_or_conflict(self):
        reviews = [{"user": {"login": "lead"}, "state": "CHANGES_REQUESTED", "body": "No", "html_url": "u1"}]
        comments = [gitar(APPROVED), gitar(APPROVED, path="lib/a.dart")]
        snap = snapshot(pr=pull(mergeable_state="dirty"), reviews=reviews, comments=comments)
        verdict, report, _text, code = run(snap)
        self.assertEqual((pr_wait.ACTION, 1), (verdict, code))
        self.assertIn("changes requested by lead", report.blockers[0])
        self.assertIn(f"comment from {GITAR} on lib/a.dart:12", report.blockers[1])
        self.assertIn("merge conflict", report.blockers[2])
        self.assertEqual(3, len(report.blockers), report.blockers)

    def test_qualified_clean_formulas_stay_action(self):
        # Every known formula in lower case after a qualifying "but"/"aber" (#784, #854); capitalized ones count as
        # their own sentence.
        english = (
            "no issues found.",
            "no open issues found.",
            "no open findings; approved.",
            "no issues were found.",
            *(formula[0].lower() + formula[1:] for formula in ENGLISH_FORMULAS),
        )
        german = tuple(formula[0].lower() + formula[1:] for formula in GERMAN_FORMULAS)
        separators = {"space": " ", "line break": "\n", "blank line": "\n\n", "ellipsis": "...\n\n"}
        qualifiers = (("A column drops, but", english, "e.g. "), ("Die Spalte fällt weg, aber", german, "z. B. "))
        for qualifier, formulas, abbreviation in qualifiers:
            prefixes = {name: qualifier + separator for name, separator in separators.items()}
            prefixes["abbreviation"] = f"{qualifier} {abbreviation}"
            for formula, (separator, prefix) in itertools.product(formulas, prefixes.items()):
                with self.subTest(formula=formula, separator=separator):
                    body = AND_NO_ISSUES.replace(AND_NO_ISSUES_END, prefix + formula)
                    self.assertNotEqual(AND_NO_ISSUES, body)
                    verdict, report = pr_wait.evaluate(snapshot(comments=[gitar(body)]))
                    self.assertEqual(pr_wait.ACTION, verdict, report.info)

    def test_lower_case_foreign_prefix_or_trailing_text_after_a_formula_stays_action(self):
        cases = (
            "keine offenen Befunde.",
            "freigegeben; es wurden keine offenen Probleme gefunden.",
            "Keine offenen Punkte gefunden, bis auf X.",
            "Keine offenen Befunde. Bitte noch X prüfen.",
            "Mostly approved; no issues were found.",
            "Approved; no open findings so far.",
            "Approved with no open findings, except one.",
            "Mostly approved with no open findings.",
            "Keine offenen Findings; nicht freigegeben.",
            "Keine offenen Findings; freigegeben mit Vorbehalt.",
            "Keine offenen Findings; freigegeben. Aber prüfen.",
            "Keine offenen Findings; der Change ist nicht freigegeben.",
            "Die Änderung wurde nicht genehmigt; es wurden keine offenen Probleme gefunden.",
            "Die Änderung wurde genehmigt; es wurden keine offenen Probleme gefunden, bis auf Y.",
            "Zwei Probleme offen; es wurden keine offenen Probleme gefunden.",
            "Der OpenSpec-Change wurde archiviert; es wurden keine offenen Probleme gefunden.",
        )
        for formula in cases:
            with self.subTest(formula):
                verdict, report = pr_wait.evaluate(
                    snapshot(comments=[gitar(APPROVED.replace("No issues found.", formula))])
                )
                self.assertEqual(pr_wait.ACTION, verdict, report.info)

    def test_open_mixed_unknown_or_foreign_gitar_content_stays_action(self):
        open_finding = REVIEW.replace("✅ <b>Edge Case:</b>", "⚠️ <b>Edge Case:</b>")
        cases = {
            "mixed counter": CI_AND_REVIEW.replace("1 closed / 1 findings", "1 closed / 2 findings"),
            "open badge": APPROVED.replace("<kbd>🟢 Low risk</kbd>", "<kbd>🟢 Low risk</kbd> <kbd>1 open</kbd>"),
            "changes badge": APPROVED.replace("✅ Approved", "⚠️ Changes requested"),
            "no approval": APPROVED.replace("<kbd>✅ Approved</kbd> ", ""),
            "no verdict text": APPROVED.replace("No issues found.", "One more thing."),
            "open finding": open_finding,
            "finding without prefix": APPROVED_CLOSED_PREFIX.replace(CLOSED_FINDING, "<summary><b>Quality:</b>"),
            "finding with lower-case prefix": APPROVED_CLOSED_PREFIX.replace(
                CLOSED_FINDING, "<summary>closed: <b>Quality:</b>"
            ),
            "finding without counter": APPROVED_REVIEW.replace("</details>", REVIEW[REVIEW.index("<details>", 1) :]),
            "unknown section": APPROVED + "\n<details>\n<summary><b>Security</b></summary>\n\nLeak\n</details>\n",
            "extra text": APPROVED + "\nPlease also rename the helper.\n",
            "verdict mid sentence": APPROVED.replace(
                "No issues found.", "No issues found in the docs, but a column drops."
            ),
            "approval mid sentence": OPEN_FINDINGS.replace(
                "No open findings; approved.", "No open findings; approved, but a column drops."
            ),
            "and no issues, but": AND_NO_ISSUES.replace(
                AND_NO_ISSUES_END, AND_NO_ISSUES_END[:-1] + ", but a column drops."
            ),
            "tip with extra text": CI_AND_REVIEW.replace(
                "gitar auto-apply:on</code>\n", "gitar auto-apply:on</code>, build broken\n"
            ),
            "verification text": APPROVED.replace(
                "<kbd>No rules evaluated</kbd>", "<kbd>No rules evaluated</kbd> 1 failed"
            ),
            "failed rule": APPROVED.replace("No rules evaluated", "1 rule failed"),
            "rule without badge": APPROVED.replace(
                "<b>Rules</b> <kbd>No rules evaluated</kbd>", "<b>Rules</b> 1 failed"
            ).replace("<kbd>Not enabled</kbd>", ""),
            "nested badge": CI_AND_REVIEW.replace(
                "<kbd>1 closed / 1 findings</kbd>", "<kbd>1 closed / 1 findings</kbd> <kbd><b>1 open</b></kbd>"
            ),
            "boilerplate only": APPROVED[APPROVED.index(VERIFICATION_START) :],
            "unbalanced": APPROVED_REVIEW.replace("</details>", ""),
            "quoted": "CI failed earlier; the <b>Code Review</b> said ✅ Approved, No issues found.",
        }
        for name, body in cases.items():
            with self.subTest(name):
                verdict, report = pr_wait.evaluate(snapshot(comments=[gitar(body)]))
                self.assertEqual(pr_wait.ACTION, verdict, report.info)
        verdict, report = pr_wait.evaluate(snapshot(comments=[gitar(APPROVED, login="reviewer")]))
        self.assertEqual(pr_wait.ACTION, verdict)

    def test_changed_gitar_notices_stay_action(self):
        cases = {
            "trial with extra sentence": NOTICES.replace(TRIAL_END, TRIAL_END + " Reply to this comment."),
            "trial link to another domain": NOTICES.replace(
                "https://app.gitar.ai/upgrade?", "https://example.com/upgrade?"
            ),
            "other high-volume text": NOTICES.replace(HIGH_VOLUME, "> This author is opening PRs at a high volume."),
            "unknown line after important": NOTICES.replace(
                "> [!IMPORTANT]\n", "> [!IMPORTANT]\n> Rotate your token.\n"
            ),
        }
        for name, body in cases.items():
            with self.subTest(name):
                self.assertNotEqual(NOTICES, body)
                verdict, report = pr_wait.evaluate(snapshot(comments=[gitar(body)]))
                self.assertEqual(pr_wait.ACTION, verdict, report.info)

    def test_open_finding_beside_gitar_notices_stays_action(self):
        def with_review(review):
            return NOTICES[: NOTICES.index(REVIEW_START)] + review + NOTICES[NOTICES.index(VERIFICATION_START) :]

        self.assertEqual(pr_wait.READY, pr_wait.evaluate(snapshot(comments=[gitar(with_review(REVIEW))]))[0])
        open_finding = REVIEW.replace("✅ <b>Edge Case:</b>", "⚠️ <b>Edge Case:</b>")
        self.assertNotEqual(REVIEW, open_finding)
        verdict, _report, text, code = run(snapshot(comments=[gitar(with_review(open_finding))]))
        self.assertEqual((pr_wait.ACTION, 1), (verdict, code), text)
        self.assertIn(f"action: comment from {GITAR}", text)

    def test_usage_notices_without_a_review_are_info_and_ready(self):
        free_plan, monthly_limit = "free plan notice, no review", "monthly review limit notice, no review"
        limit_reached = "monthly review limit reached, no review"
        for name, body, reason in (
            ("free plan", FREE_PLAN, free_plan),
            ("other link parameters", FREE_PLAN.replace("utm_source=github&", "ref=pr&"), free_plan),
            ("monthly limit", MONTHLY_LIMIT, monthly_limit),
            ("other date", MONTHLY_LIMIT.replace("**January 1**", "**May 31**"), monthly_limit),
            ("limit reached", LIMIT_REACHED, limit_reached),
            ("limit reached, other date", LIMIT_REACHED.replace("January 1", "May 31"), limit_reached),
            ("both", FREE_PLAN + MONTHLY_LIMIT, f"{free_plan}; {monthly_limit}"),
            ("beside a clean review", FREE_PLAN + APPROVED, "Code Review approved, no issues found"),
        ):
            with self.subTest(name):
                verdict, report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.READY, 0), (verdict, code), text)
                self.assertIn(f"info: comment from {GITAR} needs no action ({reason})", text)
                self.assertFalse(any("--since" in line for line in report.info), report.info)

    def test_changed_usage_notices_without_a_review_stay_action(self):
        open_finding = REVIEW.replace("✅ <b>Edge Case:</b>", "⚠️ <b>Edge Case:</b>")
        unchanged = {FREE_PLAN, MONTHLY_LIMIT, LIMIT_REACHED}
        cases = {
            "free plan with extra sentence": FREE_PLAN.replace(FREE_PLAN_END, FREE_PLAN_END + " Reply here."),
            "free plan with extra line": FREE_PLAN.replace(FREE_PLAN_END, FREE_PLAN_END + "\n> Rotate your token."),
            "free plan link to another domain": FREE_PLAN.replace("https://app.gitar.ai/", "https://example.com/"),
            "footer to another domain": FREE_PLAN.replace("(https://gitar.ai)", "(https://example.com)"),
            "limit with extra sentence": MONTHLY_LIMIT.replace(MONTHLY_LIMIT_END, MONTHLY_LIMIT_END + " Reply here."),
            "limit with another address": MONTHLY_LIMIT.replace("support@gitar.ai", "support@example.com"),
            "limit with other text as date": MONTHLY_LIMIT.replace("**January 1**", "**January 1 or never**"),
            "failed rule": MONTHLY_LIMIT.replace("No rules evaluated", "1 rule failed"),
            "auto-approval with another badge": MONTHLY_LIMIT.replace(
                "<b>Auto-approval</b> <kbd>Not enabled</kbd>", "<b>Auto-approval</b> <kbd>Blocked</kbd>"
            ),
            "free plan beside an open finding": FREE_PLAN + open_finding,
            "limit beside an open finding": MONTHLY_LIMIT + open_finding,
            "reached with extra sentence": LIMIT_REACHED.replace(MONTHLY_LIMIT_END, MONTHLY_LIMIT_END + " Reply here."),
            "reached with extra line": LIMIT_REACHED + "Rotate your token.\n",
            "reached with another address": LIMIT_REACHED.replace("support@gitar.ai", "support@example.com"),
            "reached with other text as date": LIMIT_REACHED.replace("January 1", "January 1 or never"),
            "reached beside an open finding": LIMIT_REACHED + open_finding,
        }
        for name, body in cases.items():
            with self.subTest(name):
                self.assertNotIn(body, unchanged)
                verdict, _report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.ACTION, 1), (verdict, code), text)
        for body in (FREE_PLAN, MONTHLY_LIMIT, LIMIT_REACHED):
            for foreign in (gitar(body, login="reviewer"), gitar(body, path="scripts/pr_wait.py")):
                self.assertEqual(pr_wait.ACTION, pr_wait.evaluate(snapshot(comments=[foreign]))[0])

    def test_open_source_footer_counts_only_with_its_exact_text(self):
        open_finding = REVIEW.replace("✅ <b>Edge Case:</b>", "⚠️ <b>Edge Case:</b>")
        self.assertNotEqual(REVIEW, open_finding)
        cases = {
            "extra sentence": OPEN_SOURCE.replace(OPEN_SOURCE_END, OPEN_SOURCE_END + ". Reply here."),
            "another domain": OPEN_SOURCE.replace("(https://gitar.ai)", "(https://example.com)"),
            "beside an open finding": OPEN_SOURCE + open_finding,
        }
        for name, body in cases.items():
            with self.subTest(name):
                self.assertNotEqual(OPEN_SOURCE, body)
                verdict, _report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.ACTION, 1), (verdict, code), text)

    def test_a_gitar_spinner_is_info_and_never_awaited(self):
        # The default --since is the head commit's time, so each of these was edited after the head (PR #1172).
        for name, body in (
            ("alone", SPINNER),
            ("above the limit notice", SPINNER + MONTHLY_LIMIT),
            ("above an approval", SPINNER + APPROVED),
            ("above unchecked dependencies", SPINNER + DEPENDENCIES),
        ):
            with self.subTest(name):
                verdict, report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.READY, 0), (verdict, code), text)
                self.assertIn(f"info: comment from {GITAR} needs no action (progress spinner, no review result)", text)
                self.assertFalse(any("--since" in line for line in report.info), report.info)

    def test_a_gitar_spinner_above_open_or_unknown_content_needs_action(self):
        # PR #1096: Gitar puts the spinner above its last review and leaves the open findings below it.
        spinner = MONTHLY_LIMIT + SPINNER + "\n\n"
        open_finding = REVIEW.replace("✅ <b>Edge Case:</b>", "⚠️ <b>Edge Case:</b>")
        for name, body, expected in (
            ("closed findings", spinner + REVIEW, pr_wait.READY),
            ("open finding", spinner + open_finding, pr_wait.ACTION),
            ("changes requested", spinner + REVIEW.replace("✅ Approved", "⚠️ Changes requested"), pr_wait.ACTION),
            ("failed rule", spinner.replace("No rules evaluated", "1 rule failed"), pr_wait.ACTION),
            ("unknown section", spinner + "<details>\n<summary><b>Security</b></summary>\n</details>", pr_wait.ACTION),
            ("unbalanced", spinner + "<details>", pr_wait.ACTION),
        ):
            with self.subTest(name):
                verdict, _report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((expected, pr_wait.EXIT_CODES[expected]), (verdict, code), text)

    def test_a_foreign_or_inline_spinner_is_pending(self):
        for foreign in (gitar(SPINNER, login="other-bot[bot]"), gitar(SPINNER, path="scripts/pr_wait.py")):
            verdict, report, text, code = run(snapshot(comments=[foreign]))
            self.assertEqual((pr_wait.PENDING, 3, []), (verdict, code, report.blockers), text)

    def test_a_running_gitar_check_or_suite_is_not_awaited(self):
        running = check("Gitar", status="in_progress", conclusion=None, app="gitar-bot")
        suite = {"status": "in_progress", "latest_check_runs_count": 1, "app": {"slug": "gitar-bot"}}
        unstable = pull(mergeable_state="unstable")
        verdict, _report, text, code = run(
            snapshot(pr=unstable, checks=[check("Build and test"), running], suites=[suite])
        )
        self.assertEqual((pr_wait.READY, 0), (verdict, code), text)
        self.assertIn("info: Gitar check still running, not awaited: Gitar", text)
        verdict, _report, text, code = run(snapshot(pr=unstable, suites=[suite]))
        self.assertEqual((pr_wait.READY, 0), (verdict, code), text)

    def test_only_the_app_decides_whether_a_running_check_is_awaited(self):
        gitar_check = check("Review", status="in_progress", conclusion=None, app="gitar-bot")
        other = check("Gitar", status="in_progress", conclusion=None)
        verdict, report, text, code = run(snapshot(checks=[other, gitar_check]))
        self.assertEqual((pr_wait.PENDING, 3), (verdict, code), text)
        self.assertEqual(["checks running: Gitar"], report.pending)

    def test_a_failed_gitar_check_needs_action(self):
        failed = check("Gitar", conclusion="failure", app="gitar-bot")
        verdict, report, text, code = run(snapshot(checks=[check("Build and test"), failed]))
        self.assertEqual((pr_wait.ACTION, 1), (verdict, code), text)
        self.assertIn("failed check: Gitar (failure)", report.blockers[0])

    def test_a_head_with_only_gitar_checks_is_pending(self):
        for status, conclusion in (("in_progress", None), ("completed", "success")):
            with self.subTest(status):
                only = [check("Gitar", status=status, conclusion=conclusion, app="gitar-bot")]
                verdict, report, text, code = run(snapshot(checks=only, runs=pr_runs()))
                self.assertEqual((pr_wait.PENDING, 3), (verdict, code), text)
                self.assertIn("no checks reported on the head yet", report.pending)

    def test_unchecked_dependencies_need_no_action_for_any_total(self):
        lines = "".join(f"⬜ `pkg{n}@1.0.{n}` <kbd>Not checked</kbd>\n" for n in range(5))
        bodies = {
            "two": DEPENDENCIES.replace("0/51 checked", "0/2 checked").replace("46 more dependencies", ""),
            "none": DEPENDENCIES.replace("0/51 checked", "0/0 checked")
            .replace("46 more dependencies", "")
            .replace(DEPENDENCIES[DEPENDENCIES.index("<dl>") : DEPENDENCIES.index("</dl>") + 5], ""),
            "other packages": DEPENDENCIES.replace(
                DEPENDENCIES[DEPENDENCIES.index("⬜") : DEPENDENCIES.index("\n\n</dd>")], lines.strip()
            ),
            "scoped package": DEPENDENCIES.replace("`args@2.7.0`", "`@types/node@20.1.0`"),
        }
        for name, body in bodies.items():
            with self.subTest(name):
                self.assertNotEqual(DEPENDENCIES, body)
                verdict, report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.READY, 0), (verdict, code), text)
                self.assertFalse(any("--since" in line for line in report.info), report.info)
                self.assertIn(f"info: comment from {GITAR} needs no action (Code Review approved", text)

    def test_checked_or_unclear_dependencies_stay_action(self):
        child = "<summary><b>Dependencies</b> <kbd>0/51 checked</kbd></summary>"
        start = DEPENDENCIES.index("<details>\n" + child)
        part = DEPENDENCIES[start : DEPENDENCIES.index("<details>\n<summary><b>Functional")]
        line = "⬜ `analyzer@13.3.0` <kbd>Not checked</kbd>"
        parent = " <kbd>Dependencies 0/51 checked</kbd>"
        rules = "<b>Rules</b> <kbd>No rules evaluated</kbd>"
        cases = {
            "checked parent": DEPENDENCIES.replace("Dependencies 0/51 checked", "Dependencies 3/51 checked"),
            "checked child": DEPENDENCIES.replace(child, child.replace("0/51", "1/51")),
            "summary text": DEPENDENCIES.replace(child, child.replace("</kbd>", "</kbd> 2 vulnerable")),
            "parent summary text": DEPENDENCIES.replace(
                "checked</kbd></summary>", "checked</kbd> 3 vulnerable</summary>", 1
            ),
            "checked both": DEPENDENCIES.replace("0/51 checked", "3/51 checked"),
            "contradicting totals": DEPENDENCIES.replace(child, child.replace("0/51", "0/50")),
            "missing status": DEPENDENCIES.replace(line, "⬜ `analyzer@13.3.0`"),
            "plain status": DEPENDENCIES.replace(line, "⬜ `analyzer@13.3.0` Not checked"),
            "vulnerable": DEPENDENCIES.replace(line, "⬜ `analyzer@13.3.0` <kbd>Vulnerable</kbd>"),
            "extra status": DEPENDENCIES.replace(line, line + " <kbd>1 CVE</kbd>"),
            "finding symbol": DEPENDENCIES.replace(line, line.replace("⬜", "⚠️")),
            "extra text": DEPENDENCIES.replace(line, line + " but outdated"),
            "more with text": DEPENDENCIES.replace("46 more dependencies", "46 more dependencies, 2 vulnerable"),
            "package without version": DEPENDENCIES.replace("`analyzer@13.3.0`", "`analyzer`"),
            "unknown nested part": DEPENDENCIES.replace(
                "</dl>", "</dl>\n<details>\n<summary><b>CVEs</b></summary>\n\nNone\n</details>"
            ),
            "unknown verification part": DEPENDENCIES.replace(parent, "").replace(
                part, part.replace("<b>Dependencies</b>", "<b>Licenses</b>")
            ),
            "two dependency parts": DEPENDENCIES.replace(part, part + part),
            "parent badge without part": DEPENDENCIES.replace(part, ""),
            "package line outside the part": DEPENDENCIES.replace(rules, rules + "\n\n" + line),
            "parent badge in the review": DEPENDENCIES.replace("risk</kbd>", "risk</kbd>" + parent),
            "rule failed beside dependencies": DEPENDENCIES.replace("No rules evaluated", "1 rule failed"),
            "open review beside dependencies": DEPENDENCIES.replace("No issues found.", "Found 1 issue."),
            "dependencies without review": DEPENDENCIES[DEPENDENCIES.index(VERIFICATION_START) :],
        }
        for name, body in cases.items():
            with self.subTest(name):
                self.assertNotEqual(DEPENDENCIES, body)
                verdict, _report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.ACTION, 1), (verdict, code), text)
                self.assertIn(f"action: comment from {GITAR}", text)

    def test_partly_checked_or_advised_dependencies_stay_action(self):
        child = "<summary><b>Dependencies</b> <kbd>7/7 checked</kbd> <kbd>No known advisories</kbd></summary>"
        line = "✅ `Microsoft.AspNetCore.OpenApi@10.0.16` <kbd>No advisories</kbd>"
        cases = {
            "partly checked child": CHECKED_DEPENDENCIES.replace(child, child.replace("7/7", "6/7")),
            "partly checked both": CHECKED_DEPENDENCIES.replace("7/7 checked", "6/7 checked"),
            "other parent total": CHECKED_DEPENDENCIES.replace("Dependencies 7/7 checked", "Dependencies 7/8 checked"),
            "advisory": CHECKED_DEPENDENCIES.replace(line, line.replace("No advisories", "1 advisory")),
            "unchecked line": CHECKED_DEPENDENCIES.replace(
                line, "⬜ `Microsoft.AspNetCore.OpenApi@10.0.16` <kbd>Not checked</kbd>"
            ),
            "missing clean badge": CHECKED_DEPENDENCIES.replace(" <kbd>No known advisories</kbd>", ""),
            "swapped badges": CHECKED_DEPENDENCIES.replace(
                child,
                child.replace(
                    "<kbd>7/7 checked</kbd> <kbd>No known advisories</kbd>",
                    "<kbd>No known advisories</kbd> <kbd>7/7 checked</kbd>",
                ),
            ),
            "extra text": CHECKED_DEPENDENCIES.replace(
                "2 more dependencies", "2 more dependencies\n\nOne package is deprecated."
            ),
            "checked block without parent badge": CHECKED_DEPENDENCIES.replace(
                " <kbd>Dependencies 7/7 checked</kbd>", ""
            ),
            "clean badge on unchecked block": DEPENDENCIES.replace(
                "<kbd>0/51 checked</kbd></summary>", "<kbd>0/51 checked</kbd> <kbd>No known advisories</kbd></summary>"
            ),
        }
        for name, body in cases.items():
            with self.subTest(name):
                self.assertNotIn(body, (CHECKED_DEPENDENCIES, DEPENDENCIES))
                verdict, _report, text, code = run(snapshot(comments=[gitar(body)]))
                self.assertEqual((pr_wait.ACTION, 1), (verdict, code), text)
                self.assertIn(f"action: comment from {GITAR}", text)

    def test_unchecked_dependencies_keep_author_inline_spinner_and_check_guards(self):
        running = [check("Build and test", status="in_progress", conclusion=None)]
        failed = [check("Build and test", conclusion="failure")]
        cases = {
            "foreign author": (snapshot(comments=[gitar(DEPENDENCIES, login="reviewer")]), pr_wait.ACTION),
            "inline": (snapshot(comments=[gitar(DEPENDENCIES, path="lib/a.dart")]), pr_wait.ACTION),
            "spinner": (snapshot(comments=[gitar(SPINNER + DEPENDENCIES)]), pr_wait.READY),
            "running check": (snapshot(checks=running, comments=[gitar(DEPENDENCIES)]), pr_wait.PENDING),
            "failed check": (snapshot(checks=failed, comments=[gitar(DEPENDENCIES)]), pr_wait.ACTION),
        }
        for name, (snap, expected) in cases.items():
            with self.subTest(name):
                verdict, _report, text, code = run(snap)
                self.assertEqual((expected, pr_wait.EXIT_CODES[expected]), (verdict, code), text)

    def test_only_actionable_comments_set_the_since_hint(self):
        later_info = comment(
            GITAR, "2026-12-01T09:00:00Z", user_type="Bot", updated="2026-12-01T12:00:00Z", body=APPROVED
        )
        report = pr_wait.evaluate(snapshot(comments=[later_info, comment("reviewer", "2026-12-01T10:30:00Z")]))[1]
        hint = [line for line in report.info if "--since" in line]
        self.assertEqual(["once these comments are handled, recheck with --since 2026-12-01T10:30:00Z"], hint)
        finding = APPROVED.replace("No issues found.", "Found 1 issue.")
        edited = comment(GITAR, "2026-12-01T09:00:00Z", user_type="Bot", updated="2026-12-01T12:00:00Z", body=finding)
        verdict, report = pr_wait.evaluate(snapshot(comments=[edited], since="2026-12-01T11:00:00Z"))
        self.assertEqual(pr_wait.ACTION, verdict)
        self.assertIn("recheck with --since 2026-12-01T12:00:00Z", report.info[-1])


class ReadTests(unittest.TestCase):
    def test_gh_api_builds_arguments_and_items_parse_one_value_per_line(self):
        done = subprocess.CompletedProcess([], 0, stdout='{"a": 1}\n\n"b"\n')
        with patch.object(pr_wait.subprocess, "run", return_value=done) as run:
            self.assertEqual([{"a": 1}, "b"], pr_wait.gh_items("repos/o/r/pulls"))
        self.assertEqual(
            ["gh", "api", "repos/o/r/pulls", "--paginate", "--jq", pr_wait.EACH_AS_JSON], run.call_args.args[0]
        )
        with patch.object(pr_wait.subprocess, "run", return_value=done) as run:
            pr_wait.gh_text("user", ".login")
        self.assertEqual(["gh", "api", "user", "--jq", ".login"], run.call_args.args[0])

    def test_gh_api_accepts_a_time_in_the_query(self):
        path = "repos/o/r/issues/comments?since=2026-12-01T12:00:00Z&per_page=100"
        with patch.object(pr_wait.subprocess, "run") as run:
            pr_wait.gh_api(path)
        self.assertEqual(["gh", "api", path], run.call_args.args[0])

    def test_gh_api_rejects_options_and_other_targets_before_running_gh(self):
        paths = ("--hostname=evil.example", "-XDELETE", "", "https://evil.example/x", "repos/o/r/pulls/7 -X", "user\n")
        for path in paths:
            with (
                self.subTest(path=path),
                patch.object(pr_wait.subprocess, "run") as run,
                self.assertRaises(ValueError),
            ):
                pr_wait.gh_api(path)
            run.assert_not_called()

    def test_sonar_is_read_in_full_only_for_the_head(self):
        listing = {"pullRequests": [{"key": "7", "commit": {"sha": HEAD}}]}
        with (
            patch.object(pr_wait.sonar_reader, "request", side_effect=[listing, {"projectStatus": {"status": "OK"}}]),
            patch.object(pr_wait.sonar_reader, "pages", side_effect=[["issue"], ["hotspot"]]) as pages,
        ):
            state = pr_wait.read_sonar(APP_KEY, 7, HEAD)
        self.assertEqual(({"status": "OK"}, ["issue"], ["hotspot"]), (state.gate, state.issues, state.hotspots))
        self.assertEqual("TO_REVIEW", pages.call_args.args[1]["status"])
        with patch.object(pr_wait.sonar_reader, "request", return_value=listing):
            self.assertIsNone(pr_wait.read_sonar(APP_KEY, 7, OLD).gate)
        with patch.object(pr_wait.sonar_reader, "request", side_effect=OSError("down")):
            self.assertEqual("down", pr_wait.read_sonar(APP_KEY, 7, HEAD).error)

    def test_expected_sonar_projects_come_from_ci_jobs_or_checks(self):
        checks = [
            check("[playskyhd_gainer_backend] SonarCloud Code Analysis"),
            check("Mobile / App analysis", status="in_progress", conclusion=None),
        ]
        self.assertEqual(["playskyhd_gainer_app", "playskyhd_gainer_backend"], pr_wait.expected_sonar(checks))
        self.assertEqual([], pr_wait.expected_sonar([check("Backend build and test", conclusion="skipped")]))

    def test_sonar_job_and_step_names_match_the_workflows(self):
        workflows = ROOT / ".github/workflows"
        ci = (workflows / "ci.yml").read_text(encoding="utf-8")
        mobile = (workflows / "mobile.yml").read_text(encoding="utf-8")
        self.assertIn(f"name: {pr_wait.SONAR_JOBS['playskyhd_gainer_backend']}\n", ci)
        self.assertIn(f"name: {pr_wait.SONAR_JOBS['playskyhd_gainer_app'].removeprefix('Mobile / ')}\n", mobile)
        self.assertIn(f"- name: {pr_wait.SONAR_BEGIN_STEP}\n        if: env.SONAR == 'true'\n", ci)

    def test_sonar_needs_match_the_workflows(self):
        workflows = ROOT / ".github/workflows"
        ci = (workflows / "ci.yml").read_text(encoding="utf-8")
        mobile = (workflows / "mobile.yml").read_text(encoding="utf-8")
        areas, shard = pr_wait.SONAR_NEEDS[APP_KEY]
        self.assertEqual((areas,), pr_wait.SONAR_NEEDS[BACKEND_KEY])
        self.assertIn(f"  changes:\n    name: {areas}\n", ci)
        for job in (pr_wait.SONAR_JOBS[BACKEND_KEY], "Mobile"):
            self.assertIn(f"    name: {job}\n    needs: changes\n", ci)
        self.assertIn(f"  flutter-tests:\n    name: {shard.removeprefix('Mobile / ')}", mobile)
        self.assertIn("    name: App analysis\n    needs: flutter-tests\n    if: inputs.sonar\n", mobile)

    def test_backend_job_without_the_sonar_token_expects_no_analysis(self):
        backend = [check("Backend build and test", check_id=5)]
        skipped = [{"name": pr_wait.SONAR_BEGIN_STEP, "status": "completed", "conclusion": "skipped"}]
        with patch.object(pr_wait, "gh_items", return_value=skipped) as steps:
            self.assertEqual([], pr_wait.expected_sonar(backend, lambda job: pr_wait.skips_sonar("o/r", job)))
        steps.assert_called_once_with("repos/o/r/actions/jobs/5", ".steps[]? | tojson")
        undecided = [{"name": pr_wait.SONAR_BEGIN_STEP, "status": "queued", "conclusion": None}]
        with patch.object(pr_wait, "gh_items", return_value=undecided):
            self.assertFalse(pr_wait.skips_sonar("o/r", backend[0]))
        with (
            patch.object(pr_wait, "gh_items", side_effect=OSError("down")),
            patch.object(sys, "stderr", io.StringIO()),
        ):
            self.assertFalse(pr_wait.skips_sonar("o/r", backend[0]))

    def test_base_drift(self):
        with patch.object(pr_wait, "gh_text", return_value="0"):
            self.assertEqual((0, []), pr_wait.read_base_drift("o/r", 7, HEAD, "main"))
        with (
            patch.object(pr_wait, "gh_text", return_value="3"),
            patch.object(pr_wait, "gh_items", side_effect=[["a", "b"], ["b", "c"]]),
        ):
            self.assertEqual((3, ["b"]), pr_wait.read_base_drift("o/r", 7, HEAD, "main"))
        with (
            patch.object(pr_wait, "gh_text", side_effect=ValueError("bad")),
            patch.object(sys, "stderr", io.StringIO()),
        ):
            self.assertEqual((None, []), pr_wait.read_base_drift("o/r", 7, HEAD, "main"))

    def test_read_runs_adds_unfinished_issue_linkage_dispatches(self):
        dispatched = linkage_run(9, None, status="in_progress", event="workflow_dispatch")
        calls = []

        def items(path, jq):
            calls.append(path)
            if "head_sha=" in path:
                return [linkage_run(1, "startup_failure")]
            return [dispatched] if "status=in_progress" in path else []

        with patch.object(pr_wait, "gh_items", side_effect=items):
            runs = pr_wait.read_runs("repos/o/r", HEAD)
        self.assertEqual([linkage_run(1, "startup_failure"), dispatched], runs)
        self.assertTrue(all("event=workflow_dispatch" in path for path in calls[1:]), calls)
        self.assertEqual(3, len(calls))
        pending = pr_wait.evaluate(snapshot(runs=pr_runs(*runs, linkage=False)))[1].pending
        self.assertEqual(
            ["Issue linkage missing on the head; issue-linkage.yml run 9 still running, wait for it, do not dispatch"],
            pending,
        )
        with patch.object(pr_wait, "gh_items", return_value=[]) as none:
            self.assertEqual([], pr_wait.read_runs("repos/o/r", HEAD))
        self.assertEqual(3, none.call_count)

    def test_fetch_snapshot_reads_everything_for_an_open_pr(self):
        def items(path, jq=pr_wait.EACH_AS_JSON):
            if path.endswith("/pulls/7"):
                return [pull()]
            if "event=workflow_dispatch" in path:
                return []
            if "/actions/runs" in path:
                self.assertIn("{id, path, event, status, conclusion}", jq)
                return [{"path": ".github/workflows/ci.yml", "conclusion": "success"}]
            if "/check-runs" in path:
                return [check("Mobile / App analysis")]
            if "/check-suites" in path or "/actions/jobs/" in path:
                return []
            return [path]

        with (
            patch.object(pr_wait, "gh_items", side_effect=items),
            patch.object(pr_wait, "gh_text", side_effect=["agent", SINCE]),
            patch.object(pr_wait, "read_sonar", return_value=pr_wait.SonarState()) as sonar,
            patch.object(pr_wait, "read_base_drift", return_value=(1, ["x"])),
        ):
            result = pr_wait.fetch_snapshot("o/r", 7)
        self.assertEqual(("agent", SINCE, 1, ["x"]), (result.viewer, result.since, result.behind, result.overlap))
        self.assertEqual(2, len(result.comments))
        self.assertEqual([{"path": ".github/workflows/ci.yml", "conclusion": "success"}], result.runs)
        sonar.assert_called_once_with(APP_KEY, 7, HEAD)
        with (
            patch.object(pr_wait, "gh_items", side_effect=items),
            patch.object(pr_wait, "gh_text", side_effect=["agent"]),
            patch.object(pr_wait, "read_sonar", return_value=pr_wait.SonarState()),
            patch.object(pr_wait, "read_base_drift", return_value=(0, [])),
        ):
            result = pr_wait.fetch_snapshot("o/r", 7, CREATED)
        self.assertEqual(CREATED, result.since)
        with patch.object(pr_wait, "gh_items", return_value=[pull(merged=True)]) as closed:
            self.assertEqual([], pr_wait.fetch_snapshot("o/r", 7).checks)
        closed.assert_called_once()


def running_snapshot():
    return snapshot(checks=[check("Build and test", status="in_progress", conclusion=None)])


class FakeClock:
    """Time only moves when the loop sleeps or a simulated read takes time."""

    def __init__(self):
        self.now = 0
        self.sleeps = []
        self.starts = []

    def monotonic(self):
        return self.now

    def sleep(self, seconds):
        self.sleeps.append(seconds)
        self.now += seconds

    def reads(self, *results, duration=0):
        """Fetch stub: each read takes `duration` seconds; the last result repeats."""
        queue = list(results)

        def fetch(_repo, _number, _since=None):
            self.starts.append(self.now)
            self.now += duration(len(self.starts)) if callable(duration) else duration
            result = queue.pop(0) if len(queue) > 1 else queue[0]
            if isinstance(result, Exception):
                raise result
            return result

        return fetch


class CommandTests(unittest.TestCase):
    def args(self, *extra):
        return pr_wait.parse_args(["7", "--interval", "10", "--timeout", "1", *extra])

    @contextmanager
    def clocked(self, clock, fetch):
        with (
            patch.object(pr_wait, "fetch_snapshot", side_effect=fetch),
            patch.object(pr_wait.time, "monotonic", side_effect=clock.monotonic),
            patch.object(pr_wait.time, "sleep", side_effect=clock.sleep),
            patch.object(sys, "stderr", io.StringIO()),
            patch.object(sys, "stdout", new_callable=io.StringIO) as out,
        ):
            yield out

    def budget(self, interval=50):
        return self.args("--since", SINCE, "--interval", str(interval))

    def test_the_last_pause_is_cut_to_the_remaining_budget(self):
        for interval, sleeps, starts in ((50, [50, 10], [0, 50, 60]), (90, [60], [0, 60])):
            with self.subTest(interval=interval):
                clock = FakeClock()
                running = running_snapshot()
                with self.clocked(clock, clock.reads(running)) as out:
                    self.assertEqual(3, pr_wait.watch(self.budget(interval)))
                self.assertEqual(sleeps, clock.sleeps)
                self.assertEqual(starts, clock.starts)
                self.assertIn("#7 pending", out.getvalue())

    def test_read_failures_stop_at_the_deadline_without_another_retry(self):
        clock = FakeClock()
        with self.clocked(clock, clock.reads(OSError("down"))) as out:
            self.assertEqual(2, pr_wait.watch(self.budget()))
        self.assertEqual([0, 50, 60], clock.starts)
        self.assertEqual([50, 10], clock.sleeps)
        self.assertEqual("#7 not readable: down\n", out.getvalue())

    def test_a_snapshot_that_outlasts_the_deadline_is_the_last_one(self):
        running = running_snapshot()
        conflict = snapshot(pr=pull(mergeable_state="dirty"))
        for result, code, text in (
            (running, 3, "#7 pending"),
            (snapshot(), 0, "#7 ready"),
            (conflict, 1, "#7 action"),
            (OSError("slow"), 2, "not readable: slow"),
        ):
            with self.subTest(expected=code):
                clock = FakeClock()
                with self.clocked(clock, clock.reads(result, duration=61)) as out:
                    self.assertEqual(code, pr_wait.watch(self.budget()))
                self.assertEqual([0], clock.starts)
                self.assertEqual([], clock.sleeps)
                self.assertEqual(61, clock.now)
                self.assertIn(text, out.getvalue())

    def test_the_closing_snapshot_after_a_cut_pause_ends_the_wait(self):
        running = running_snapshot()
        for result, code, text in (
            (running, 3, "#7 pending"),
            (snapshot(), 0, "#7 ready"),
            (OSError("slow"), 2, "#7 not readable: slow\n"),
        ):
            with self.subTest(expected=code):
                clock = FakeClock()
                first_fast = clock.reads(running, result, duration=lambda n: 0 if n == 1 else 8)
                with self.clocked(clock, first_fast) as out:
                    self.assertEqual(code, pr_wait.watch(self.args("--since", SINCE, "--interval", "60")))
                self.assertEqual([0, 60], clock.starts)
                self.assertEqual([60], clock.sleeps)
                self.assertEqual(68, clock.now)
                self.assertTrue(out.getvalue().startswith(text))
                self.assertEqual(1, out.getvalue().count("#7 "))

    def test_the_failure_limit_still_ends_the_wait_before_the_deadline(self):
        clock = FakeClock()
        with self.clocked(clock, clock.reads(OSError("down"))) as out:
            self.assertEqual(2, pr_wait.watch(self.args("--since", SINCE, "--timeout", "60")))
        self.assertEqual(pr_wait.MAX_FAILED_POLLS, len(clock.starts))
        self.assertIn("not readable: down", out.getvalue())

    def test_every_attempt_uses_the_same_cursor(self):
        seen = []
        clock = FakeClock()
        fetch = clock.reads(running_snapshot())

        def recording(repo, number, since=None):
            seen.append(since)
            return fetch(repo, number, since)

        with self.clocked(clock, recording):
            pr_wait.watch(self.args("--interval", "20"))
        self.assertEqual(4, len(seen))
        self.assertEqual(1, len(set(seen)))

    def test_parse_targets_and_reject_bad_input(self):
        self.assertEqual(("x/y", 9), pr_wait.parse_target("https://github.com/x/y/pull/9", "o/r"))
        self.assertEqual(("o/r", 9), pr_wait.parse_target("#9", "o/r"))
        for raw, repo in (("abc", "o/r"), ("0", "o/r"), ("9", "not a repo")):
            with self.subTest(raw=raw, repo=repo), self.assertRaises(ValueError):
                pr_wait.parse_target(raw, repo)
        for argv in (["abc"], ["7", "--since", "yesterday"], ["7", "--interval", "1"]):
            with (
                self.subTest(argv=argv),
                patch.object(sys, "stderr", io.StringIO()),
                self.assertRaises(SystemExit) as stop,
            ):
                pr_wait.parse_args(argv)
            self.assertEqual(2, stop.exception.code)

    def test_once_prints_the_report_and_maps_the_exit_code(self):
        with (
            patch.object(pr_wait, "fetch_snapshot", return_value=snapshot(pr=pull(mergeable_state="dirty"))),
            patch.object(sys, "stdout", new_callable=io.StringIO) as out,
        ):
            self.assertEqual(1, pr_wait.main(["7", "--once"]))
        self.assertIn("merge conflict", out.getvalue())
        with (
            patch.object(pr_wait, "fetch_snapshot", side_effect=subprocess.CalledProcessError(1, "gh")),
            patch.object(sys, "stdout", new_callable=io.StringIO) as out,
        ):
            self.assertEqual(2, pr_wait.main(["7", "--once"]))
        self.assertIn("not readable", out.getvalue())

    def test_wait_survives_a_failed_read_and_stops_when_ready(self):
        pending = snapshot(checks=[check("Build and test", status="queued", conclusion=None)])
        with (
            patch.object(pr_wait, "fetch_snapshot", side_effect=[OSError("reset"), pending, pending, snapshot()]),
            patch.object(pr_wait.time, "sleep") as sleep,
            patch.object(sys, "stderr", io.StringIO()) as err,
            patch.object(sys, "stdout", new_callable=io.StringIO) as out,
        ):
            self.assertEqual(0, pr_wait.main(["7", "--interval", "10"]))
        self.assertEqual(3, sleep.call_count)
        self.assertEqual(1, err.getvalue().count("waiting: checks running"))
        self.assertIn("#7 ready", out.getvalue())

    def test_wait_gives_up_after_repeated_read_failures_or_the_timeout(self):
        with (
            patch.object(pr_wait, "fetch_snapshot", side_effect=OSError("down")),
            patch.object(pr_wait.time, "sleep"),
            patch.object(sys, "stderr", io.StringIO()),
            patch.object(sys, "stdout", new_callable=io.StringIO) as out,
        ):
            self.assertEqual(2, pr_wait.watch(self.args()))
        self.assertIn("not readable: down", out.getvalue())
        clock = FakeClock()
        with self.clocked(clock, clock.reads(snapshot(checks=[]), duration=61)) as out:
            self.assertEqual(3, pr_wait.watch(self.args("--since", SINCE)))
        self.assertIn("pending: no checks reported", out.getvalue())

    def test_a_fixed_cursor_keeps_a_comment_written_between_two_waits(self):
        written: list[str] = []
        running = [check("Build and test", status="in_progress", conclusion=None)]

        def fake_fetch(_repo, _number, since=None):
            return snapshot(checks=running, comments=list(written), since=since)

        def wait(since):
            clock = FakeClock()

            def slow_fetch(*args, **kwargs):
                clock.now += 61
                return fake_fetch(*args, **kwargs)

            with self.clocked(clock, slow_fetch) as out:
                return pr_wait.watch(self.args("--since", since)), out.getvalue()

        self.assertEqual(3, wait(SINCE)[0])
        written.append(comment("reviewer", "2026-12-01T11:00:00Z"))
        code, report = wait(SINCE)
        self.assertEqual(1, code)
        self.assertIn("comment from reviewer", report)
        code, report = wait("2026-12-01T12:00:00Z")
        self.assertEqual(3, code)
        self.assertNotIn("comment from reviewer", report)


if __name__ == "__main__":
    unittest.main()
