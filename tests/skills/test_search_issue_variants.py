"""Search variants of one or two terms and splitting a multi-word variant without hits (issue #825), read as text from the skill source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SEARCH_ISSUE = ROOT / ".agents/skills/search-issue/SKILL.md"
ENCODING = "utf-8"
NO_DUPLICATE_SENTENCE = "Keine vollständige Duplikatfreiheit aus einer einzelnen erfolglosen Suche ableiten."
SPLIT_SENTENCE = "Eine Variante aus mehreren Wörtern mit 0 Treffern mit den einzelnen Begriffen wiederholen."


def paragraph_containing(needle):
    matches = [part for part in SEARCH_ISSUE.read_text(encoding=ENCODING).split("\n\n") if needle in part]
    if len(matches) != 1:
        raise AssertionError(f"expected one paragraph with {needle!r} in {SEARCH_ISSUE.name}, found {len(matches)}")
    return matches[0]


class SearchIssueVariantFormTests(unittest.TestCase):
    def test_example_command_uses_single_terms(self):
        command = paragraph_containing("search_issue.py --repo")
        self.assertIn("--query '<Begriff>' --query '<Synonym>'", command)
        self.assertNotIn("<Ursache>", command)
        self.assertNotIn("<Synonyme>", command)

    def test_variant_paragraph_names_and_semantics(self):
        paragraph = paragraph_containing("Retro-Backlogsuche")
        for needle in (
            "Jede Variante aus ein bis zwei Begriffen bilden und Synonyme als eigene Varianten übergeben",
            "GitHub verlangt alle Wörter einer Variante.",
            "`in:title,body` ist erlaubt;",
            "Repository, Issue-Typ, Zustand und Labels nur über die dedizierten Optionen steuern",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, paragraph)
        self.assertNotIn("Phrasen", paragraph)

    def test_zero_hit_multiword_variant_is_split(self):
        paragraph = paragraph_containing("`complete=false`")
        self.assertIn(SPLIT_SENTENCE, paragraph)
        self.assertGreater(paragraph.index(SPLIT_SENTENCE), paragraph.index(NO_DUPLICATE_SENTENCE))


if __name__ == "__main__":
    unittest.main()
