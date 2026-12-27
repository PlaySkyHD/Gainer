"""Offline checks for scripts/gitar_unrecognized.py: which Gitar texts it lists, and its exit codes."""

import io
import json
import subprocess
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
listing = load_script("gitar_unrecognized", ROOT / "scripts/gitar_unrecognized.py")
APPROVED = (ROOT / "tests/skills/fixtures/gitar/approved_pr673.md").read_text(encoding="utf-8")
FORMULA = "No issues found."
BADGE = "<kbd>✅ Approved</kbd>"


def places(body):
    return [place for place, _text in listing.unknown_parts(body)]


def run(result, *argv):
    """main() with the output of gh, or the error it ends with."""
    out, err = io.StringIO(), io.StringIO()
    reply = result if isinstance(result, Exception) else subprocess.CompletedProcess([], 0, stdout=result)
    with patch.object(listing.pr_wait.subprocess, "run", side_effect=[reply]) as gh:
        with redirect_stdout(out), redirect_stderr(err):
            code = listing.main(list(argv))
    return code, out.getvalue(), err.getvalue(), gh


class GitarUnrecognizedTests(unittest.TestCase):
    def test_known_comments_and_open_findings_are_not_listed(self):
        self.assertIn(FORMULA, APPROVED)
        self.assertIn(BADGE, APPROVED)
        opened = APPROVED.replace(BADGE, f"{BADGE} <kbd>1 closed / 2 findings</kbd>")
        for name, body in (("known approval", APPROVED), ("open finding", opened)):
            with self.subTest(name):
                self.assertEqual([], listing.unknown_parts(body))

    def test_each_unknown_part_is_listed_with_its_place(self):
        cases = {
            "section Code Review": APPROVED.replace(FORMULA, "Alles in Ordnung."),
            "section Neu": APPROVED + "\n<details>\n<summary><b>Neu</b></summary>\n\nText\n</details>\n",
            "outside the sections": "> Ein neuer Hinweis.\n\n" + APPROVED,
            "unpaired <details>": APPROVED + "\n<details>",
            "no review and no notice": "[Gitar](https://gitar.ai)",
        }
        for place, body in cases.items():
            with self.subTest(place):
                self.assertEqual([place], places(body))

    def test_report_groups_equal_texts_and_skips_comments_still_being_written(self):
        bodies = ["Neu\x1b[31m.", APPROVED, "Selten.", "Neu\x1b[31m.", '<img src="gitar-spin.svg"> Working']
        lines = [
            json.dumps({"html_url": f"https://c/{day}", "body": body, "created_at": f"2026-12-0{day}T10:00:00Z"})
            for day, body in enumerate(bodies, start=1)
        ]
        code, out, _err, gh = run("\n".join(lines), "--days", "7")
        self.assertEqual(0, code)
        self.assertEqual(
            [
                "5 Gitar comments read, 2 unrecognized texts",
                f'2x "outside the sections": {json.dumps(bodies[0])} last 2026-12-04 https://c/4',
                '1x "outside the sections": "Selten." last 2026-12-03 https://c/3',
            ],
            out.splitlines(),
        )
        command = gh.call_args.args[0]
        self.assertEqual(["gh", "api"], command[:2])
        self.assertIn('select(.user.login == "gitar-bot[bot]")', command[-1])

    def test_failed_or_empty_read_and_invalid_days_exit_with_2(self):
        for result in (subprocess.CalledProcessError(1, "gh"), subprocess.TimeoutExpired("gh", 60), "", "no json"):
            with self.subTest(result=result):
                code, out, err, _gh = run(result)
                self.assertEqual((2, ""), (code, out))
                self.assertTrue(err)
        for days in ("0", "91", "x"):
            with self.subTest(days=days), redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as stopped:
                listing.main(["--days", days])
            self.assertEqual(2, stopped.exception.code)


if __name__ == "__main__":
    unittest.main()
