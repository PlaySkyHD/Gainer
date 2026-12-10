"""Drafts of existing screens take their labels from code, read as text from refinement-readiness."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
READINESS = ROOT / ".agents/skills/refinement-readiness.md"
ENCODING = "utf-8"
BULLET_START = "- Bei UI-Entscheidungen"
RULE_PREDECESSOR = "eine bestehende Designreferenz ergänzen. "
RULE_START = "Zeigt ein Entwurf einen bestehenden Bildschirm oder ein bestehendes Sheet"
RULE_END = "neue Elemente sind im Entwurf als neu erkennbar."
COMMAND = "`git grep -n -E \"title: '|header: '|label: '\" origin/main -- <datei>`"
RULE_SUCCESSOR = " Führt das Issue neue sichtbare Elemente ein"


class RefinementDraftLabelsTests(unittest.TestCase):
    def ui_bullet(self):
        text = READINESS.read_text(encoding=ENCODING)
        bullets = [line for line in text.splitlines() if line.startswith(BULLET_START)]
        self.assertEqual(len(bullets), 1, f"expected one bullet starting with {BULLET_START!r}")
        return bullets[0]

    def rule_and_rest(self):
        bullet = self.ui_bullet()
        predecessor = bullet.find(RULE_PREDECESSOR)
        self.assertGreater(predecessor, -1, "design reference sentence not found")
        rest = bullet[predecessor + len(RULE_PREDECESSOR):]
        self.assertEqual(rest[:len(RULE_START)], RULE_START, "label rule must follow the design reference sentence")
        rule_end = rest.find(RULE_END)
        self.assertGreater(rule_end, -1, "end of the label rule not found")
        split = rule_end + len(RULE_END)
        return rest[:split], rest[split:]

    def test_rule_takes_labels_from_code(self):
        rule, _ = self.rule_and_rest()
        for needle in ("Titel, Abschnitte und Zeilen aus dessen Code", COMMAND):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)

    def test_visual_draft_duty_follows_rule(self):
        _, after = self.rule_and_rest()
        self.assertEqual(after[:len(RULE_SUCCESSOR)], RULE_SUCCESSOR)

    def test_command_pattern_finds_named_labels(self):
        rule, _ = self.rule_and_rest()
        match = re.search(r'git grep -n -E "([^"]+)"', rule)
        self.assertIsNotNone(match, "search command with pattern not found")
        pattern = re.compile(match.group(1))
        for line in ("      title: 'Mehr',", "      header: 'Sprache',", "              label: 'Pro Woche',"):
            with self.subTest(line=line):
                self.assertIsNotNone(pattern.search(line))
        self.assertIsNone(pattern.search("Text('Mehr')"))


if __name__ == "__main__":
    unittest.main()
