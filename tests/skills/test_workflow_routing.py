"""Workflow selection rules (issue #651), read as text from the skill sources."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
ARCHITECTURE = ROOT / ".agents/skills/architecture.md"
FILE_PR = ROOT / ".agents/skills/file-pr/SKILL.md"
DELIVER_ISSUE = ROOT / ".agents/skills/deliver-issue/SKILL.md"
CLAUDE = ROOT / "CLAUDE.md"
SELECTION = "## Workflow-Auswahl"


def read(path):
    return path.read_text(encoding="utf-8")


def section(path, heading):
    text = read(path)
    match = re.search(rf"^{re.escape(heading)}\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    if match is None:
        raise AssertionError(f"{heading!r} missing in {path.name}")
    return match.group(1)


def description(path):
    text = read(path)
    match = re.search(r"^description: (.+)$", text, re.M)
    if match is None:
        raise AssertionError(f"description missing in {path.name}")
    return match.group(1)


class WorkflowSelectionTests(unittest.TestCase):
    def test_architecture_has_three_selection_cases(self):
        body = section(ARCHITECTURE, SELECTION)
        cases = [line for line in body.splitlines() if line.startswith("- ")]
        self.assertEqual(len(cases), 3, cases)
        for case, skill in zip(cases, ("deliver-issue", "file-pr", "pr-delivery")):
            with self.subTest(skill=skill):
                self.assertIn(skill, case)
        self.assertIn("ursprünglichen Arbeitsziel", body)

    def test_explicit_full_send_or_full_stop_takes_precedence(self):
        intro = section(ARCHITECTURE, SELECTION).split("\n- ", 1)[0]
        self.assertIn("full-send oder full-stop", intro)
        self.assertIn("Vorrang", intro)

    def test_selection_section_follows_pr_skill_paragraph(self):
        text = read(ARCHITECTURE)
        self.assertLess(text.index("PR-Skills aus tstack"), text.index(SELECTION))
        self.assertLess(text.index(SELECTION), text.index("## Übergaben und Wiederaufnahme"))

    def test_claude_md_points_to_selection_section(self):
        self.assertIn(".agents/skills/architecture.md#workflow-auswahl", read(CLAUDE))

    def test_file_pr_is_limited_to_prepared_branches(self):
        desc = description(FILE_PR)
        self.assertIn("already prepared branch", desc)
        self.assertIn("deliver-issue", desc)

    def test_file_pr_hands_routing_back_to_caller(self):
        body = read(FILE_PR).split("# File PR", 1)[1]
        intro = body.split("## ", 1)[0]
        self.assertIn("return the routing correction to the caller", intro)
        self.assertIn("full-send", intro)
        self.assertNotIn("[deliver-issue](", body)

    def test_deliver_issue_names_implementation_with_pr(self):
        self.assertIn("Implementierungsaufträge mit gewünschtem PR, sobald ein refinetes Issue vorliegt", description(DELIVER_ISSUE))


if __name__ == "__main__":
    unittest.main()
