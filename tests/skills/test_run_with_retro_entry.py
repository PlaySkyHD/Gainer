"""Repository entry rule in run-with-retro (issue #655), read as text from the skill source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
RUN_WITH_RETRO = ROOT / ".agents/skills/run-with-retro/SKILL.md"
ENTRY_HEADING = "Repository-Einstieg:"


def entry_paragraph():
    text = RUN_WITH_RETRO.read_text(encoding="utf-8")
    start = text.find(ENTRY_HEADING)
    if start == -1:
        raise AssertionError("repository entry paragraph missing in run-with-retro")
    end = text.find("\n\n", start)
    return text[start:end], start, text


class RunWithRetroEntryTests(unittest.TestCase):
    def test_entry_paragraph_precedes_target_skill_steps(self):
        _, start, text = entry_paragraph()
        first_step = text.find("\n1. ")
        self.assertNotEqual(first_step, -1)
        self.assertLess(start, first_step)

    def test_entry_paragraph_names_files_and_reuse(self):
        paragraph, _, _ = entry_paragraph()
        for term in ("`CLAUDE.md`", "`AGENTS.md`", "automatisch geladen", "existierende Dateien", "bereits gelesene oder automatisch geladene Fassungen"):
            with self.subTest(term=term):
                self.assertIn(term, paragraph)


if __name__ == "__main__":
    unittest.main()
