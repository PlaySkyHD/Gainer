"""Serial idea/refinement work and the search rate-limit resume point (issue #822), read as text from the skill sources."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SKILLS = ROOT / ".agents/skills"
ENCODING = "utf-8"
RUN_WITH_RETRO = SKILLS / "run-with-retro" / "SKILL.md"
STEP_2 = "2. "


def lines_starting_with(path, prefix):
    matches = [line for line in path.read_text(encoding=ENCODING).splitlines() if line.startswith(prefix)]
    if len(matches) != 1:
        raise AssertionError(f"expected one line starting with {prefix!r} in {path.name}, found {len(matches)}")
    return matches[0]


def paragraph_containing(path, needle):
    matches = [part for part in path.read_text(encoding=ENCODING).split("\n\n") if needle in part]
    if len(matches) != 1:
        raise AssertionError(f"expected one paragraph with {needle!r} in {path.name}, found {len(matches)}")
    return matches[0]


class RunWithRetroSerialTests(unittest.TestCase):
    def test_step_2_processes_several_ideas_or_issues_in_sequence(self):
        step = lines_starting_with(RUN_WITH_RETRO, STEP_2)
        for needle in (
            "Mehrere Ideen oder Issues in einem Auftrag nacheinander bearbeiten.",
            "nur auf ausdrücklichen Nutzerauftrag",
            "](../batch-delivery.md)",
            "30 Search-Anfragen pro Minute",
            "den vollen Kontext",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, step)

    def test_step_2_limits_a_subagent_to_one_refinement_and_keeps_the_package_check(self):
        step = lines_starting_with(RUN_WITH_RETRO, STEP_2)
        for needle in (
            "Ein Unteragent übernimmt höchstens ein Refinement",
            "Folge-Issues gibt er als Queue zurück",
            "eigenen Auftrag",
            "nennt der Auftrag des Unteragenten das Paket",
            "setzt kein Todo",
            "](../refinement-readiness.md#paketprüfung-gemeinsam-refineter-issues)",
            "`ready` und Todo",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, step)


class RefinementQueueSerialTests(unittest.TestCase):
    def test_follow_up_queue_is_refined_in_sequence(self):
        paragraph = paragraph_containing(SKILLS / "refinement/SKILL.md", "Folge-Issues gehören zur Refinement-Arbeit")
        self.assertIn("jedes enthaltene Issue nacheinander", paragraph)
        self.assertIn("Parallele Unteragenten nur auf ausdrücklichen Nutzerauftrag", paragraph)
        self.assertIn("](../batch-delivery.md)", paragraph)
        self.assertNotIn("run-with-retro/SKILL.md", paragraph)


class SearchIssueRateLimitTests(unittest.TestCase):
    def test_rate_limit_paragraph_names_the_reset_command(self):
        paragraph = paragraph_containing(SKILLS / "search-issue/SKILL.md", "Rate-Limit-Fehler")
        for needle in (
            "`gh api rate_limit --jq .resources.search.reset`",
            "Unix-Zeit",
            "einmal",
            "keine automatische Retry-Schleife",
            "vermeintlich leere Suche",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, paragraph)


if __name__ == "__main__":
    unittest.main()
