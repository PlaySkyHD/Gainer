"""The local build skips exactly the Sonar rules for C# that ci.yml excludes for the PR gate (agent-workflows spec).

SonarAnalyzer.CSharp reports the Sonar rules in the build of src/ (Directory.Build.props). Each csharpsquid entry of
sonar.issue.ignore.multicriteria in ci.yml needs a section in .editorconfig that sets the rule to none for the same
path, and the other way round; otherwise the local build and the gate disagree.
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CI = ROOT / ".github/workflows/ci.yml"
EDITORCONFIG = ROOT / ".editorconfig"

CI_ENTRY = re.compile(r"sonar\.issue\.ignore\.multicriteria\.(\w+)\.(ruleKey|resourceKey)=(\S+)")
SECTION = re.compile(r"^\[([^\]]+)\]\s*$")
SONAR_NONE = re.compile(r"^dotnet_diagnostic\.(S\d+)\.severity\s*=\s*none\s*$")


def ci_exclusions(text):
    """(rule, path) for every csharpsquid ignore entry; a resourceKey ending in ** covers the C# files below it."""
    entries: dict[str, dict[str, str]] = {}
    for key, field, value in CI_ENTRY.findall(text):
        entries.setdefault(key, {})[field] = value
    pairs = set()
    for entry in entries.values():
        rule = entry.get("ruleKey", "")
        if rule.startswith("csharpsquid:"):
            pairs.add((rule.removeprefix("csharpsquid:"), entry["resourceKey"]))
    return pairs


def editorconfig_exclusions(text):
    """(rule, path) for every Sonar rule a file section sets to none; [dir/**.cs] stands for resourceKey dir/**."""
    pairs = set()
    section = None
    for line in text.splitlines():
        if match := SECTION.match(line):
            section = match.group(1)
        elif section and (match := SONAR_NONE.match(line.strip())):
            path = section.removesuffix(".cs") if section.endswith("**.cs") else section
            pairs.add((match.group(1), path))
    return pairs


def mismatch(ci_text, editorconfig_text):
    ci = ci_exclusions(ci_text)
    local = editorconfig_exclusions(editorconfig_text)
    return sorted(ci - local), sorted(local - ci)


class SonarExclusionsMirrorTests(unittest.TestCase):
    def test_editorconfig_mirrors_the_csharp_exclusions_of_ci(self):
        only_ci, only_editorconfig = mismatch(CI.read_text(), EDITORCONFIG.read_text())
        self.assertEqual(only_ci, [], "csharpsquid exclusion in ci.yml without a none section in .editorconfig")
        self.assertEqual(only_editorconfig, [], "Sonar rule set to none in .editorconfig without an entry in ci.yml")

    def test_ci_lists_csharp_exclusions(self):
        self.assertIn(("S1144", "src/Gainer.Core/Security/UserOwnedEntity.cs"), ci_exclusions(CI.read_text()))

    def test_exclusion_only_in_ci_is_reported(self):
        ci = (
            "/d:sonar.issue.ignore.multicriteria.e1.ruleKey=csharpsquid:S6667\n"
            "/d:sonar.issue.ignore.multicriteria.e1.resourceKey=src/A.cs\n"
            "/d:sonar.issue.ignore.multicriteria.e2.ruleKey=githubactions:S8550\n"
            "/d:sonar.issue.ignore.multicriteria.e2.resourceKey=.github/workflows/x.yml\n"
        )
        self.assertEqual(
            mismatch(ci, "[*.cs]\ndotnet_diagnostic.S3776.severity = warning\n"), ([("S6667", "src/A.cs")], [])
        )

    def test_exclusion_only_in_editorconfig_is_reported(self):
        editorconfig = (
            "[src/Mcp/**.cs]\ndotnet_diagnostic.S107.severity = none\ndotnet_diagnostic.CA1822.severity = none\n"
        )
        self.assertEqual(mismatch("", editorconfig), ([], [("S107", "src/Mcp/**")]))

    def test_directory_glob_matches_its_resource_key(self):
        ci = (
            "/d:sonar.issue.ignore.multicriteria.e6.ruleKey=csharpsquid:S107\n"
            "/d:sonar.issue.ignore.multicriteria.e6.resourceKey=src/Mcp/**\n"
        )
        self.assertEqual(mismatch(ci, "[src/Mcp/**.cs]\ndotnet_diagnostic.S107.severity = none\n"), ([], []))


if __name__ == "__main__":
    unittest.main()
