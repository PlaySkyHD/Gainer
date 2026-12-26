"""Offline checks for scripts/ci_test_results.py: which results count for a class, and the exit codes."""

import io
import json
import subprocess
import unittest
import zipfile
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
script = load_script("ci_test_results", ROOT / "scripts/ci_test_results.py")
HEAD = "a" * 40
RUN = {"id": 7, "head_sha": HEAD, "run_attempt": 2, "html_url": "https://run/7"}
ARTIFACT = {"id": 9, "expired": False, "created_at": "2026-12-26T15:35:54Z"}
MESSAGE = "message of a failed test"


def trx(*rows, prolog=""):
    """A TRX file; rows are (id, class, test, outcome), and rows with the same id share one definition."""
    results = "".join(
        f'<UnitTestResult testId="{key}" testName="{test}" outcome="{outcome}"><Output>{MESSAGE}</Output></UnitTestResult>'
        for key, _class, test, outcome in rows
    )
    definitions = "".join(
        f'<UnitTest id="{key}"><TestMethod className="{name}" name="M"/></UnitTest>'
        for key, name in {key: name for key, name, _test, _outcome in rows}.items()
    )
    return (
        f'{prolog}<TestRun xmlns="http://microsoft.com/schemas/VisualStudio/TeamTest/2010">'
        f"<Results>{results}</Results><TestDefinitions>{definitions}</TestDefinitions></TestRun>"
    )


def archive(*reports):
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w") as target:
        for number, report in enumerate(reports):
            target.writestr(f"{number}.trx", report)
    return buffer.getvalue()


REPORTS = archive(
    trx(
        ("1", "Unit.DataTests", "Row (1)", "Passed"),
        ("1", "Unit.DataTests", "Row (2)", "Passed"),
        ("2", "Unit.SameTests", "Ok", "Passed"),
        ("3", "Unit.OuterTests", "OuterOk", "Passed"),
        ("4", "Unit.OuterTests+InnerTests", "InnerSkipped", "NotExecuted"),
        ("5", "Unit.FailingTests", "Good", "Passed"),
        ("6", "Unit.FailingTests", "Bad\x7f", "Failed"),
    ),
    trx(("1", "Integration.SameTests", "Ok", "Passed")),
)


def run(name, reports=REPORTS, runs=(RUN,), artifacts=(ARTIFACT,)):
    """main() with the answers of gh: pull request, runs, artifacts, download."""
    lines = [[{"head": {"sha": HEAD}}], runs, artifacts]
    answers = [subprocess.CompletedProcess([], 0, stdout="\n".join(map(json.dumps, items))) for items in lines]
    download = reports if isinstance(reports, Exception) else subprocess.CompletedProcess([], 0, stdout=reports)
    out, err = io.StringIO(), io.StringIO()
    with patch.object(subprocess, "run", side_effect=[*answers, download]) as gh:
        with redirect_stdout(out), redirect_stderr(err):
            code = script.main(["12", name])
    return code, out.getvalue(), err.getvalue(), gh


class CiTestResultsTests(unittest.TestCase):
    def test_every_row_of_a_passed_class_counts(self):
        code, out, _err, _gh = run("DataTests")
        self.assertEqual(0, code)
        self.assertEqual(
            [
                f"head {HEAD}, https://run/7 attempt 2, test-reports of 2026-12-26T15:35:54Z",
                '"Passed" "Row (1)"',
                '"Passed" "Row (2)"',
                '2 of 2 results Passed in "Unit.DataTests"',
            ],
            out.splitlines(),
        )

    def test_failed_skipped_and_missing_results_exit_with_1_without_messages(self):
        cases = {
            "FailingTests": "1 of 2 results",
            "InnerTests": "0 of 1 results",
            "Tests": "0 of 0 results",
        }
        for name, summary in cases.items():
            with self.subTest(name):
                code, out, _err, _gh = run(name)
                self.assertEqual(1, code)
                self.assertIn(summary, out)
                self.assertNotIn(MESSAGE, out)

    def test_a_name_in_two_projects_needs_the_namespace(self):
        code, out, err, _gh = run("SameTests")
        self.assertEqual((2, ""), (code, out))
        self.assertIn('"Integration.SameTests", "Unit.SameTests"', err)
        self.assertEqual(0, run("Unit.SameTests")[0])

    def test_long_names_from_the_files_are_cut(self):
        long = "x" * 5000
        reports = archive(
            trx(("1", f"Unit.{long}.DataTests", long, long)),
            trx(("1", f"Other.{long}.DataTests", "Ok", "Passed")),
        )
        code, out, _err, _gh = run(f"Unit.{long}.DataTests", reports=reports)
        self.assertEqual(1, code)
        self.assertIn("0 of 1 results", out)
        ambiguous = run("DataTests", reports=reports)
        self.assertEqual(2, ambiguous[0])
        self.assertIn('"Other.xxx', ambiguous[2])
        self.assertIn('"Unit.xxx', ambiguous[2])
        orphan = run(
            "DataTests",
            reports=archive(trx(("1", "Unit.DataTests", "Ok", "Passed")).replace('testId="1"', f'testId="{long}"')),
        )
        self.assertEqual(2, orphan[0])
        for text in (out, ambiguous[2], orphan[2]):
            self.assertNotIn("x" * (script.MAX_ERROR + 1), text)
        self.assertNotIn("x" * (script.MAX_NAME + 1), out + ambiguous[2])

    def test_an_outer_class_does_not_include_its_nested_class(self):
        self.assertEqual(0, run("OuterTests")[0])
        self.assertEqual(1, run("OuterTests+InnerTests")[0])

    def test_the_newest_run_and_artifact_are_read(self):
        old_run, old_artifact = dict(RUN, id=6), dict(ARTIFACT, id=8)
        code, _out, _err, gh = run("DataTests", runs=(old_run, RUN), artifacts=(old_artifact, ARTIFACT))
        self.assertEqual(0, code)
        paths = [call.args[0][2] for call in gh.call_args_list]
        self.assertIn(f"head_sha={HEAD}", paths[1])
        self.assertIn("/runs/7/artifacts", paths[2])
        self.assertTrue(paths[3].endswith("/artifacts/9/zip"))

    def test_unreadable_results_exit_with_2(self):
        entity = '<!DOCTYPE x [<!ENTITY e "v">]>'
        cases: dict[str, dict] = {
            "run of another head": {"runs": (dict(RUN, head_sha="b" * 40),)},
            "no artifact": {"artifacts": ()},
            "expired": {"artifacts": (dict(ARTIFACT, expired=True),)},
            "download failed": {"reports": subprocess.CalledProcessError(1, "gh")},
            "no archive": {"reports": b"no zip"},
            "no file": {"reports": archive()},
            "no XML": {"reports": archive("text")},
            "unknown encoding": {"reports": archive('<?xml version="1.0" encoding="foo"?><TestRun/>')},
            "entities": {"reports": archive(trx(("1", "Unit.DataTests", "Ok", "Passed"), prolog=entity))},
        }
        for name, answers in cases.items():
            with self.subTest(name):
                code, out, err, _gh = run("DataTests", **answers)
                self.assertEqual((2, ""), (code, out))
                self.assertTrue(err)


if __name__ == "__main__":
    unittest.main()
