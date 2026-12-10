"""Confirmed visual drafts in refinement-readiness are described as text, read as text."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
READINESS = ROOT / ".agents/skills/refinement-readiness.md"
ENCODING = "utf-8"
BULLET_START = "- Bei UI-Entscheidungen"
RULE_PREDECESSOR = "die Bestätigung des Nutzers mit Datum unter den Entscheidungen festhalten. "
RULE_START = "Der veröffentlichte Auftrag beschreibt den bestätigten Entwurf vollständig in Text"
RULE_END = "ein Bild im Issue ergänzt die Beschreibung höchstens."
AGENTIC_SENTENCE = "Agentic erzeugt keinen Entwurf als Ersatz für eine fehlende Nutzerentscheidung"


class RefinementDraftTextTests(unittest.TestCase):
    def ui_bullet(self):
        text = READINESS.read_text(encoding=ENCODING)
        bullets = [line for line in text.splitlines() if line.startswith(BULLET_START)]
        self.assertEqual(len(bullets), 1, f"expected one bullet starting with {BULLET_START!r}")
        return bullets[0]

    def rule_and_rest(self):
        bullet = self.ui_bullet()
        predecessor = bullet.find(RULE_PREDECESSOR)
        self.assertGreater(predecessor, -1, "confirmation sentence not found")
        rest = bullet[predecessor + len(RULE_PREDECESSOR):]
        self.assertEqual(rest[:len(RULE_START)], RULE_START, "draft rule must follow the confirmation sentence")
        rule_end = rest.find(RULE_END)
        self.assertGreater(rule_end, -1, "end of the draft rule not found")
        split = rule_end + len(RULE_END)
        return rest[:split], rest[split:]

    def test_rule_requires_text_per_view(self):
        rule, _ = self.rule_and_rest()
        for needle in (
            "vollständig in Text",
            "je Ansicht Zustand, sichtbare Texte, Beispielwerte, große Schrift und VoiceOver.",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)

    def test_rule_rejects_local_files_and_image_only(self):
        rule, _ = self.rule_and_rest()
        for needle in (
            "Lokale Entwurfsdateien erreicht die Delivery nicht;",
            RULE_END,
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)

    def test_agentic_sentence_stays_after_rule(self):
        _, after = self.rule_and_rest()
        self.assertIn(AGENTIC_SENTENCE, after)


if __name__ == "__main__":
    unittest.main()
