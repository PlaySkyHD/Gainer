"""Documentation-source hints in refinement-readiness.md, read as text."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
READINESS = ROOT / ".agents/skills/refinement-readiness.md"
REFINEMENT = ROOT / ".agents/skills/refinement/SKILL.md"
ENCODING = "utf-8"


def external_tool_item():
    lines = READINESS.read_text(encoding=ENCODING).splitlines()
    matches = [line for line in lines if line.startswith("- Hängt ein erwartetes Ergebnis vom Verhalten eines Fremdwerkzeugs ab")]
    if len(matches) != 1:
        raise AssertionError(f"expected one external-tool item, found {len(matches)}")
    return matches[0]


class RefinementReadinessDocSourceTests(unittest.TestCase):
    def test_apple_hint_follows_github_hint_in_same_item(self):
        item = external_tool_item()
        github = item.find("repo:github/docs")
        apple = item.find("https://developer.apple.com/tutorials/data/documentation/<pfad>.json")
        self.assertGreater(github, -1)
        self.assertGreater(apple, github)

    def test_apple_hint_names_subschema_and_field_locations(self):
        item = external_tool_item()
        for needle in (
            "curl -s --max-time 20",
            "<pfad>/<name>-data.dictionary.json",
            "primaryContentSections[].items[]",
            "attributes[kind=allowedValues]",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, item)

    def test_apple_hint_names_parent_references_for_overloaded_symbols(self):
        item = external_tool_item()
        apple = item.find("https://developer.apple.com/tutorials/data/documentation/<pfad>.json")
        subschema = item.find("<pfad>/<name>-data.dictionary.json")
        for needle in ("references[].url", "healthkit/hkhealthstore/delete(_:withcompletion:)-17hzm"):
            with self.subTest(needle=needle):
                position = item.find(needle)
                self.assertGreater(position, apple)
                self.assertLess(position, subschema)


def refinement_step(number):
    prefix = f"{number}. "
    matches = [line for line in REFINEMENT.read_text(encoding=ENCODING).splitlines() if line.startswith(prefix)]
    if len(matches) != 1:
        raise AssertionError(f"expected one step {number}, found {len(matches)}")
    return matches[0]


class RefinementDecisionSourceTests(unittest.TestCase):
    def test_readiness_check_in_step_6_checks_decision_sources(self):
        step = refinement_step(6)
        check = step.find("Entscheidungsabgleich")
        self.assertGreater(check, step.find("notwendige Abhängigkeiten geklärt"))
        self.assertLess(check, step.find("Das Ergebnis ist vor Veröffentlichung vorläufig"))
        for needle in (
            "Scope, Speicherung/Sync, Agent-Zugriff und Nutzerbedienung",
            "ausdrückliche Nutzerentscheidung",
            "belegter bestehender Produktvertrag",
            "technische Ausgestaltung getrennt",
            "Ein Agent-Vorschlag, das Ist-Verhalten",
            "unbeantwortete Empfehlung ersetzt keine Nutzerentscheidung über eine neue Produktgrenze",
            "kein `ready` und kein Todo",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, step)

    def test_decision_check_is_not_duplicated_in_readiness_contract(self):
        self.assertNotIn("Entscheidungsabgleich", READINESS.read_text(encoding=ENCODING))


class RefinementVisualDraftTests(unittest.TestCase):
    def test_hybrid_shows_visual_draft_before_publishing(self):
        items = [line for line in READINESS.read_text(encoding=ENCODING).splitlines() if "visuellen Entwurf zeigen" in line]
        self.assertEqual(len(items), 1)
        for needle in (
            "neue sichtbare Elemente",
            "im Klärungsmodus hybrid vor der Veröffentlichung",
            "eigenständige HTML-Seite oder Bild, keine ASCII-Vorschau",
            "Bestätigung des Nutzers mit Datum unter den Entscheidungen",
            "Agentic erzeugt keinen Entwurf als Ersatz für eine fehlende Nutzerentscheidung",
            "Schritt 6 von [refinement](refinement/SKILL.md)",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, items[0])


if __name__ == "__main__":
    unittest.main()
