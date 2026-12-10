"""Calculation rules need sources and a check for long-run offset, read as text from refinement-readiness."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
READINESS = ROOT / ".agents/skills/refinement-readiness.md"
NUTRITION_SPEC = ROOT / "openspec/specs/nutrition-targets/spec.md"
ENCODING = "utf-8"
SECTION = "## Designphase im Refinement"
BULLET_START = "- Rechenregeln, die Messwerte in Ziele, Budgets oder Empfehlungen übersetzen"
PREDECESSOR_START = "- Gewählte Lösung mit Begründung"
SUCCESSOR_START = "- Ändert ein Issue Datenkategorien"
OBSERVED_TDEE = "tdee-observed-v1"
RATE_MISS = "Auslöser Rate verfehlt"


def design_section_lines():
    lines = READINESS.read_text(encoding=ENCODING).splitlines()
    start = lines.index(SECTION)
    end = next(i for i in range(start + 1, len(lines)) if lines[i].startswith("## "))
    return lines[start + 1:end]


class RefinementCalculationRulesTests(unittest.TestCase):
    def rule_index(self, lines):
        matches = [i for i, line in enumerate(lines) if line.startswith(BULLET_START)]
        self.assertEqual(len(matches), 1, f"expected one bullet starting with {BULLET_START!r}")
        return matches[0]

    def test_rule_stands_in_design_section_between_its_neighbours(self):
        lines = design_section_lines()
        index = self.rule_index(lines)
        before, after = lines[index - 1], lines[index + 1]
        self.assertEqual(before[:len(PREDECESSOR_START)], PREDECESSOR_START, "rule must follow the chosen-solution bullet")
        self.assertEqual(after[:len(SUCCESSOR_START)], SUCCESSOR_START, "rule must precede the privacy bullet")

    def test_rule_requires_source_per_rule_and_constant(self):
        lines = design_section_lines()
        rule = lines[self.rule_index(lines)]
        self.assertIn(
            "nennen je Regel und Konstante eine fachliche Quelle (Studie oder Review mit Jahr) "
            "oder die bestehende Spec-Anforderung.",
            rule,
        )

    def test_rule_checks_long_run_offset(self):
        lines = design_section_lines()
        rule = lines[self.rule_index(lines)]
        for needle in (
            "ob die Regel über viele Tage einen systematischen Versatz erzeugt",
            "einseitige Begrenzungen wie `max(0, …)`",
            "Median statt Mittelwert bei additiven Größen",
            f"(`{OBSERVED_TDEE}`, „{RATE_MISS}“)",
            "Einen gewollten Versatz mit Größe und Begründung festhalten.",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)

    def test_named_control_loops_exist_in_nutrition_spec(self):
        spec = NUTRITION_SPEC.read_text(encoding=ENCODING)
        self.assertIn(f"`{OBSERVED_TDEE}`", spec)
        self.assertIn(f"### Requirement: {RATE_MISS}\n", spec)


if __name__ == "__main__":
    unittest.main()
