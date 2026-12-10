"""apple-design names the app-design spec as Gainer's binding conventions; refine-issue and routing point there."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SKILLS = ROOT / ".agents/skills"
APPLE_DESIGN = SKILLS / "apple-design/SKILL.md"
REFINE_ISSUE = SKILLS / "refine-issue/SKILL.md"
ROUTING = SKILLS / "specialist-routing.md"
SPEC_PATH = "openspec/specs/app-design/spec.md"
SPEC = ROOT / SPEC_PATH
ENCODING = "utf-8"

INTRO_START = "Im UI-Refinement liefert dieser L1-Skill"
PRECEDENCE = (
    "Bestehende Gainer-/Cupertino-Komponenten und native Plattformkonventionen haben Vorrang. "
    f"Gainers Konventionen für die iPhone-App stehen verbindlich in `{SPEC_PATH}`."
)
READ_COMMAND = f"`git grep -n 'Requirement:' origin/main -- {SPEC_PATH}`"
READ_STEP = (
    "Vor jeder Designentscheidung für die iPhone-App die Anforderungen der Spec auflisten "
    f"({READ_COMMAND}) und die betroffenen samt Szenarien lesen"
)
CONFLICT_RULE = "Widerspricht dabei ein Grundsatz unten oder eine native Plattformkonvention dieser Spec, gilt die Spec."
NAMED_REQUIREMENTS = (
    "Listenzeilen und Gesten",
    "Bestätigungsdialoge",
    "Bestätigung, Fehler und Haptik",
)
PRINCIPLE = "a confirmation dialog only for genuinely destructive, irreversible actions"
REFERENCE = "(Spec `app-design`, Regel in apple-design)"


def paragraph(path: Path, start: str) -> str:
    paragraphs = [
        block.strip()
        for block in path.read_text(encoding=ENCODING).split("\n\n")
        if block.strip().startswith(start)
    ]
    if len(paragraphs) != 1:
        raise AssertionError(f"{path.name}: expected one paragraph starting with {start!r}, found {len(paragraphs)}")
    return paragraphs[0]


class AppleDesignAppSpecTests(unittest.TestCase):
    def setUp(self):
        self.intro = paragraph(APPLE_DESIGN, INTRO_START)

    def test_intro_names_spec_as_binding_for_iphone_with_read_step(self):
        self.assertIn(PRECEDENCE, self.intro)
        self.assertIn(READ_STEP, self.intro)

    def test_spec_wins_over_principles_and_native_conventions(self):
        self.assertIn(CONFLICT_RULE, self.intro)
        self.assertIn("Eine Abweichung ist eine Produktentscheidung samt Spec-Delta.", self.intro)

    def test_named_requirements_exist_in_spec(self):
        self.assertTrue(SPEC.is_file(), SPEC_PATH)
        headings = set(re.findall(r"^### Requirement: (\S.*)$", SPEC.read_text(encoding=ENCODING), re.MULTILINE))
        for name in NAMED_REQUIREMENTS:
            with self.subTest(name=name):
                self.assertIn(f"„{name}“", self.intro)
                self.assertIn(name, headings)

    def test_example_quotes_principle_from_skill(self):
        self.assertIn(f"„{PRINCIPLE}“", self.intro)
        body = APPLE_DESIGN.read_text(encoding=ENCODING).replace(self.intro, "")
        self.assertIn(PRINCIPLE, body)


class RefineIssueAppSpecTests(unittest.TestCase):
    def test_ui_paragraph_points_to_spec_and_rule(self):
        text = paragraph(REFINE_ISSUE, "Bei UI-Aufgaben")
        self.assertIn(f"Gainer-Konventionen {REFERENCE} anwenden", text)


class SpecialistRoutingAppSpecTests(unittest.TestCase):
    def test_apple_design_paragraph_points_to_spec_and_rule(self):
        text = paragraph(ROUTING, "Bei fachlich betroffenen UI-Entscheidungen")
        self.assertIn(f"Gainer-/Flutter-/Cupertino-Konventionen gelten {REFERENCE}", text)


if __name__ == "__main__":
    unittest.main()
