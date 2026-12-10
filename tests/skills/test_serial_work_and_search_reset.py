"""Serial idea/refinement work and the search rate-limit resume point (issue #822), read as text from the skill sources."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SKILLS = ROOT / ".agents/skills"
ENCODING = "utf-8"
RUN_WITH_RETRO = SKILLS / "run-with-retro" / "SKILL.md"
REFINEMENT = SKILLS / "refinement" / "SKILL.md"
FOLLOW_UP_PARAGRAPH = "Folge-Issues gehören zur Refinement-Arbeit"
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
            "Für diese Ideen oder Issues parallele Unteragenten oder Sessions nur auf ausdrücklichen Nutzerauftrag",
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
            "Nennt sein Auftrag ein Paket gemeinsam refineter Issues oder entstehen Folge-Issues",
            "nur vorläufig und setzt kein Todo",
            "zusätzlich zum Originalauftrag in jeden Auftrag an einen Unteragenten",
            "Beschränkung auf das eine Issue, Rückgabe der Folge-Issues und gegebenenfalls das Paket",
            "](../refinement-readiness.md#paketprüfung-gemeinsam-refineter-issues)",
            "Danach speichert er Bereitschaft und Übergabemodus im jeweiligen Issue",
            "Body vorher neu lesen, Fremdänderungen einarbeiten statt überschreiben, danach zurücklesen",
            "Erst dann bestätigt er `ready` und Todo",
            "`ready` und Todo",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, step)


class RefinementQueueSerialTests(unittest.TestCase):
    def test_follow_up_queue_is_refined_in_sequence(self):
        paragraph = paragraph_containing(REFINEMENT, FOLLOW_UP_PARAGRAPH)
        self.assertIn("jedes enthaltene Issue nacheinander", paragraph)
        self.assertIn("Parallele Unteragenten nur auf ausdrücklichen Nutzerauftrag", paragraph)
        self.assertIn("](../batch-delivery.md)", paragraph)
        self.assertNotIn("run-with-retro/SKILL.md", paragraph)

    def test_subagent_with_returned_queue_reports_provisional_readiness(self):
        paragraph = paragraph_containing(REFINEMENT, FOLLOW_UP_PARAGRAPH)
        self.assertIn("Gibt ein solcher Auftrag die Folge-Issues an einen Auftraggeber zurück", paragraph)
        self.assertIn("die eigene Bereitschaft nur vorläufig melden", paragraph)
        self.assertIn("`ready` und Übergabemodus noch nicht im Issue speichern und kein Todo setzen", paragraph)

    def test_package_check_is_skipped_only_without_follow_up_issues(self):
        step = lines_starting_with(REFINEMENT, "8. ")
        self.assertIn("Bei nur einem Issue ohne Folge-Issues entfällt dieser Schritt", step)
        self.assertIn("übernimmt der Auftraggeber die Paketprüfung, führt er sie aus", step)
        self.assertIn("Schritt 9 meldet `refined=true` und `ready` hier nur vorläufig", step)


class SearchIssueRateLimitTests(unittest.TestCase):
    def test_rate_limit_paragraph_names_the_reset_command(self):
        paragraph = paragraph_containing(SKILLS / "search-issue/SKILL.md", "Rate-Limit-Fehler")
        for needle in (
            "`gh api rate_limit --jq .resources.search.reset`",
            "Unix-Zeit",
            "einmal",
            "als Blocker melden",
            "keine automatische Retry-Schleife",
            "vermeintlich leere Suche",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, paragraph)


if __name__ == "__main__":
    unittest.main()
