"""scripts/ci_changes.py: which CI jobs run for a change (ci.yml, job changes)."""

import contextlib
import io
import re
import subprocess
import unittest
from pathlib import Path

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
changes = load_script("ci_changes", ROOT / "scripts/ci_changes.py")
# Files the scanner indexes as code (Sonar component tree of playskyhd_gainer_backend).
ANALYSED = re.compile(r"(\.(cs|py|js|ps1|sh|html)|/Dockerfile[^/]*|^/\.github/.*\.ya?ml)$")


def sonar_exclusions():
    match = re.search(r'/d:sonar\.exclusions="([^"]+)"', (ROOT / ".github/workflows/ci.yml").read_text())
    assert match, "sonar.exclusions not found in ci.yml"
    return match.group(1).split(",")


def glob_regex(pattern):
    parts = re.split(r"(\*\*/|\*\*|\*)", pattern)
    wildcards = {"**/": "(?:.*/)?", "**": ".*", "*": "[^/]*"}
    return re.compile("".join(wildcards.get(part, re.escape(part)) for part in parts) + "$")


class CiChangesTests(unittest.TestCase):
    def test_every_file_sonar_analyses_runs_the_backend_job(self):
        tracked = subprocess.run(
            ["git", "ls-files"], cwd=ROOT, check=True, text=True, capture_output=True
        ).stdout.splitlines()
        excluded = [glob_regex(pattern) for pattern in sonar_exclusions()]
        skipped = [
            path
            for path in tracked
            if ANALYSED.search("/" + path)
            and not any(pattern.match(path) for pattern in excluded)
            and not changes.is_backend(path)
        ]
        self.assertEqual([], skipped)

    def test_dart_change_runs_only_the_flutter_jobs(self):
        self.assertEqual({"mobile"}, changes.areas(["apps/mobile/lib/main.dart\n"]))

    def test_swift_change_runs_the_ios_jobs(self):
        self.assertEqual({"mobile", "native"}, changes.areas(["apps/mobile/ios/Runner/AppDelegate.swift"]))

    def test_model_change_runs_only_tlc(self):
        self.assertEqual({"formal"}, changes.areas(["formal/sync/Sync.tla"]))

    def test_skill_text_and_spec_need_no_build(self):
        self.assertEqual(set(), changes.areas([".agents/skills/tdd/SKILL.md", "openspec/specs/x/spec.md"]))

    def test_openspec_manifests_need_no_build_but_the_wrapper_runs_the_backend_job(self):
        self.assertEqual(set(), changes.areas(["tools/openspec/package.json", "tools/openspec/package-lock.json"]))
        self.assertEqual({"backend"}, changes.areas(["tools/openspec/openspec.sh"]))
        self.assertEqual({"backend"}, changes.areas(["tools/openspec/package-helper.sh"]))

    def test_ci_definition_change_runs_everything(self):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            changes.main(["--all"])
        self.assertEqual(set(changes.AREAS), changes.areas([".github/workflows/ci.yml"]))
        self.assertEqual([f"{area}=true" for area in changes.AREAS], output.getvalue().splitlines())


if __name__ == "__main__":
    unittest.main()
