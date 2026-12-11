"""The backend Sonar workflow runs for every tracked file its scanner analyses outside apps/."""

import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github/workflows/sonar-backend.yml"
# Files the scanner indexes as code (Sonar component tree of playskyhd_gainer_backend).
ANALYSED = re.compile(r"(\.(cs|py|js|ps1|sh|html)|/Dockerfile[^/]*|^/\.github/.*\.ya?ml)$")


def path_filters(event):
    text = WORKFLOW.read_text()
    block = text.split(f"  {event}:\n", 1)[1].split("    paths:\n", 1)[1]
    filters = []
    for line in block.splitlines():
        if not line.startswith("      - "):
            break
        filters.append(line[8:].strip())
    return filters


def exclusions():
    match = re.search(r'/d:sonar\.exclusions="([^"]+)"', WORKFLOW.read_text())
    assert match, "sonar.exclusions not found"
    return match.group(1).split(",")


def glob_regex(pattern):
    parts = re.split(r"(\*\*/|\*\*|\*)", pattern)
    wildcards = {"**/": "(?:.*/)?", "**": ".*", "*": "[^/]*"}
    return re.compile("".join(wildcards.get(part, re.escape(part)) for part in parts) + "$")


def matches(patterns, path):
    return any(glob_regex(pattern).match(path) for pattern in patterns)


class SonarBackendPathTests(unittest.TestCase):
    def test_push_and_pull_request_filters_are_identical(self):
        self.assertEqual(path_filters("push"), path_filters("pull_request"))

    def test_every_analysed_file_triggers_the_workflow(self):
        tracked = subprocess.run(
            ["git", "ls-files"], cwd=ROOT, check=True, text=True, capture_output=True
        ).stdout.splitlines()
        excluded = exclusions()
        filters = path_filters("pull_request")
        missing = [
            path
            for path in tracked
            if ANALYSED.search("/" + path) and not matches(excluded, path) and not matches(filters, path)
        ]
        self.assertEqual([], missing)

    def test_glob_translation(self):
        self.assertTrue(matches([".github/**"], ".github/actions/setup-flutter-linux/action.yml"))
        self.assertTrue(matches(["**/Migrations/**"], "src/Gainer.Infrastructure/Persistence/Migrations/a.cs"))
        self.assertFalse(matches(["scripts/*.py"], "scripts/skills-overview/build.py"))


if __name__ == "__main__":
    unittest.main()
