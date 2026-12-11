"""Every job that can run for a pull request ends within 12 minutes (testing.instructions.md, "Laufzeit")."""

import re
import unittest
from pathlib import Path

WORKFLOWS = Path(__file__).resolve().parents[2] / ".github/workflows"
BUDGET_MINUTES = 12
# Jobs of mobile.yml that run only for a dispatch or schedule on main (signing and TestFlight).
RELEASE_ONLY = {"dispatch-guard", "signed-ipa", "testflight-external"}
JOB = re.compile(r"^  ([a-z0-9-]+):\n((?:    .*\n|\n)*)", re.MULTILINE)
# A job that release and TestFlight calls share may give them more time; the value after || is the CI one.
SIGNED = "(inputs.build_signed_ipa || inputs.upload_testflight)"
SIGNED_INPUTS = ("build_signed_ipa", "upload_testflight")
TIMEOUT = re.compile(
    r"^    timeout-minutes: (?:(\d+)|\$\{\{ " + re.escape(SIGNED) + r" && \d+ \|\| (\d+) \}\})$", re.MULTILINE
)


def jobs(workflow):
    text = (WORKFLOWS / workflow).read_text()
    return dict(JOB.findall(text.split("\njobs:\n", 1)[1]))


def called_workflows():
    """ci.yml and every local workflow it calls."""
    return ["ci.yml"] + [
        match.group(1)
        for body in jobs("ci.yml").values()
        if (match := re.search(r"^    uses: \./\.github/workflows/(\S+)$", body, re.MULTILINE))
    ]


class CiBudgetTests(unittest.TestCase):
    def test_pull_request_jobs_declare_a_timeout_within_the_budget(self):
        over = []
        for workflow in called_workflows():
            for name, body in jobs(workflow).items():
                if name in RELEASE_ONLY or re.search(r"^    uses: ", body, re.MULTILINE):
                    continue
                timeout = TIMEOUT.search(body)
                if not timeout or int(timeout.group(1) or timeout.group(2)) > BUDGET_MINUTES:
                    over.append(f"{workflow}:{name}")
        self.assertEqual([], over)

    def test_ci_never_takes_the_release_timeouts(self):
        calls = [body for body in jobs("ci.yml").values() if re.search(r"^    uses: ", body, re.MULTILINE)]
        self.assertTrue(calls)
        for body in calls:
            for name in SIGNED_INPUTS:
                self.assertNotRegex(body, rf"(?m)^      {name}:", name)

    def test_release_only_jobs_never_run_for_pull_requests(self):
        mobile = jobs("mobile.yml")
        for name in RELEASE_ONLY:
            condition = re.search(r"^    if: (.*)$", mobile[name], re.MULTILINE)
            self.assertIn("github.event_name == 'workflow_dispatch'", condition.group(1) if condition else "", name)


if __name__ == "__main__":
    unittest.main()
