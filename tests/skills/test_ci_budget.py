"""Every job that can run for a pull request ends within 12 minutes (testing.instructions.md, "Laufzeit")."""

import re
import unittest
from pathlib import Path

WORKFLOWS = Path(__file__).resolve().parents[2] / ".github/workflows"
BUDGET_MINUTES = 12
# Jobs of mobile.yml that run only for a dispatch or schedule on main (signing and TestFlight).
RELEASE_ONLY = {"dispatch-guard", "signed-ipa", "testflight-external"}
JOB = re.compile(r"^  ([a-z0-9-]+):\n((?:    .*\n|\n)*)", re.MULTILINE)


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
                timeout = re.search(r"^    timeout-minutes: (\d+)$", body, re.MULTILINE)
                if not timeout or int(timeout.group(1)) > BUDGET_MINUTES:
                    over.append(f"{workflow}:{name}")
        self.assertEqual([], over)

    def test_release_only_jobs_never_run_for_pull_requests(self):
        mobile = jobs("mobile.yml")
        for name in RELEASE_ONLY:
            condition = re.search(r"^    if: (.*)$", mobile[name], re.MULTILINE)
            self.assertIn("github.event_name == 'workflow_dispatch'", condition.group(1) if condition else "", name)


if __name__ == "__main__":
    unittest.main()
