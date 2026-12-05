"""Documentation-source hints in refinement-readiness.md, read as text."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
READINESS = ROOT / ".agents/skills/refinement-readiness.md"


def external_tool_item():
    lines = READINESS.read_text(encoding="utf-8").splitlines()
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


if __name__ == "__main__":
    unittest.main()
