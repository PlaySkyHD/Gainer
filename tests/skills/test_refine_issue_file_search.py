"""Search for open issues touching the same files in refine-issue, read as text."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
REFINE_ISSUE = ROOT / ".agents/skills/refine-issue/SKILL.md"
ENCODING = "utf-8"
PARAGRAPH_START = "Prüfe den Vorschlag gegen den aktuellen Zielstand"
FIRST_SENTENCE_END = "nicht nur die im Issue genannte Datei. "
RULE_START = "Im schreibenden Refinement für die zentralen Dateien des Designs (höchstens fünf) nacheinander offene Issues"
RULE_END = "ein Suchfehler wie HTTP 403 ist kein leeres Ergebnis."


class RefineIssueFileSearchTests(unittest.TestCase):
    def file_search_rule(self):
        text = REFINE_ISSUE.read_text(encoding=ENCODING)
        paragraphs = [line for line in text.splitlines() if line.startswith(PARAGRAPH_START)]
        self.assertEqual(len(paragraphs), 1, f"expected one paragraph starting with {PARAGRAPH_START!r}")
        paragraph = paragraphs[0]
        first_end = paragraph.find(FIRST_SENTENCE_END)
        self.assertGreater(first_end, -1, "first sentence of the paragraph not found")
        rest = paragraph[first_end + len(FIRST_SENTENCE_END):]
        self.assertEqual(rest[:len(RULE_START)], RULE_START, "file search rule must follow the first sentence")
        rule_end = rest.find(RULE_END)
        self.assertGreater(rule_end, -1, "end of the file search rule not found")
        return rest[:rule_end + len(RULE_END)]

    def test_rule_names_the_search_command_and_its_limits(self):
        rule = self.file_search_rule()
        for needle in (
            "nacheinander offene Issues mit dem Dateinamen suchen",
            "bei mehrdeutigen Namen wie `SKILL.md` mit dem Pfad ab dem Elternordner",
            '`gh search issues --repo <repo> "<dateiname>" --state open`',
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)

    def test_rule_classifies_hits_as_prerequisite_or_order(self):
        rule = self.file_search_rule()
        for needle in (
            "Ändert ein anderer Treffer dieselbe Datei oder dieselbe Spec-Anforderung, gehört er unter Abhängigkeiten",
            "als native harte Voraussetzung über link-issue-relations, wenn das Issue seine Leistung nutzt",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)

    def test_rule_records_the_result_and_search_errors(self):
        rule = self.file_search_rule()
        for needle in (
            "sonst als empfohlene Reihenfolge mit Grund. Gesuchte Dateien und Ergebnis dort auch ohne Treffer festhalten",
            "ein Suchfehler wie HTTP 403 ist kein leeres Ergebnis.",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)


if __name__ == "__main__":
    unittest.main()
