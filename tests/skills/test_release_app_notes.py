"""App and TestFlight notes derived from the draft release body (AC 1 and 2 of #596)."""
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import release_app_notes  # noqa: E402

MARKER = "<!-- gainer-release-notes: v0.3.0 sha=" + "b" * 40 + " -->"
BODY = f"""{MARKER}

## Intern

- Interne Änderung.

## Fehlerbehebungen

- Der **Timer** läuft weiter.

## Neu und verbessert

<!-- Entwurf: noch kürzen -->
- Neue `Heatmap` im [Fortschritt](https://example.invalid/x).
  Mit Wochenansicht.
* Zweiter Punkt mit __Betonung__.

## Sonstiges

- Fällt weg.

## KI-Assistenten

- Aktualisiere den Gainer-Connector.
"""


class AppNotesTests(unittest.TestCase):
    def test_keeps_only_user_sections_in_fixed_order(self):
        notes = release_app_notes.app_notes(BODY, "v0.3.0")
        self.assertEqual("0.3.0", notes["version"])
        self.assertEqual(["Neu und verbessert", "Fehlerbehebungen", "KI-Assistenten"],
                         [s["title"] for s in notes["sections"]])

    def test_strips_markup_and_joins_continuation_lines(self):
        notes = release_app_notes.app_notes(BODY, "v0.3.0")
        self.assertEqual(["Neue Heatmap im Fortschritt. Mit Wochenansicht.", "Zweiter Punkt mit Betonung."],
                         notes["sections"][0]["items"])
        self.assertEqual(["Der Timer läuft weiter."], notes["sections"][1]["items"])
        self.assertEqual(["Aktualisiere den Gainer-Connector."], notes["sections"][2]["items"])

    def test_drops_marker_comments_and_other_sections(self):
        text = json.dumps(release_app_notes.app_notes(BODY, "v0.3.0"), ensure_ascii=False)
        for dropped in ("gainer-release-notes", "Entwurf", "Interne", "Fällt weg", "Intern"):
            self.assertNotIn(dropped, text)

    def test_only_internal_section_gives_empty_sections(self):
        body = f"{MARKER}\n\n## Intern\n\n- Nur intern.\n"
        self.assertEqual({"version": "0.3.0", "sections": []}, release_app_notes.app_notes(body, "v0.3.0"))

    def test_only_ai_assistants_section_gives_app_notes(self):
        body = f"{MARKER}\n\n## KI-Assistenten\n\n- Connector aktualisieren.\n\n## Intern\n\n- Weg.\n"
        self.assertEqual({"version": "0.3.0",
                          "sections": [{"title": "KI-Assistenten", "items": ["Connector aktualisieren."]}]},
                         release_app_notes.app_notes(body, "v0.3.0"))

    def test_empty_section_is_omitted(self):
        body = f"{MARKER}\n\n## Neu und verbessert\n\n- Neu.\n\n## Fehlerbehebungen\n\n"
        notes = release_app_notes.app_notes(body, "v0.3.0")
        self.assertEqual(["Neu und verbessert"], [s["title"] for s in notes["sections"]])

    def test_sub_heading_keeps_section(self):
        body = f"{MARKER}\n\n## Neu und verbessert\n\n### Training\n\n- Neu.\n\n## Intern\n\n- Weg.\n"
        self.assertEqual([{"title": "Neu und verbessert", "items": ["Neu."]}],
                         release_app_notes.app_notes(body, "v0.3.0")["sections"])

    def test_empty_body(self):
        self.assertEqual({"version": "0.3.0", "sections": []}, release_app_notes.app_notes(None, "v0.3.0"))
        self.assertEqual({"version": "0.3.0", "sections": []}, release_app_notes.app_notes("", "v0.3.0"))

    def test_json_is_single_line_ascii(self):
        line = release_app_notes.to_json(release_app_notes.app_notes(BODY, "v0.3.0"))
        self.assertNotIn("\n", line)
        self.assertTrue(line.isascii())
        self.assertEqual(release_app_notes.app_notes(BODY, "v0.3.0"), json.loads(line))


def notes_with(items):
    return {"version": "0.3.0", "sections": [{"title": "Neu und verbessert", "items": items},
                                             {"title": "Fehlerbehebungen", "items": ["Fix."]}]}


class WhatsNewTextTests(unittest.TestCase):
    def test_plain_text_format(self):
        text = release_app_notes.whats_new_text(release_app_notes.app_notes(BODY, "v0.3.0"))
        self.assertEqual("Neu und verbessert:\n• Neue Heatmap im Fortschritt. Mit Wochenansicht.\n"
                         "• Zweiter Punkt mit Betonung.\n\nFehlerbehebungen:\n• Der Timer läuft weiter.\n\n"
                         "KI-Assistenten:\n• Aktualisiere den Gainer-Connector.", text)

    def test_empty_sections_give_empty_text(self):
        self.assertEqual("", release_app_notes.whats_new_text({"version": "0.3.0", "sections": []}))

    def test_text_at_limit_is_unchanged(self):
        text = release_app_notes.whats_new_text(notes_with(["x" * 10]))
        self.assertEqual(text, release_app_notes.whats_new_text(notes_with(["x" * 10]), limit=len(text)))

    def test_long_text_is_cut_at_whole_items(self):
        items = [f"Punkt {n} " + "x" * 90 for n in range(60)]
        text = release_app_notes.whats_new_text(notes_with(items))
        self.assertLessEqual(len(text), 4000)
        self.assertTrue(text.endswith("\n…"))
        lines = text.splitlines()[1:-1]
        self.assertTrue(lines)
        for line in lines:
            self.assertIn(line.removeprefix("• "), items)
        self.assertNotIn("Fehlerbehebungen:", text)

    def test_cut_never_leaves_a_bare_section_title(self):
        notes = notes_with(["a" * 40])
        notes["sections"][1]["items"] = ["b" * 40]
        text = release_app_notes.whats_new_text(notes, limit=70)
        self.assertEqual("Neu und verbessert:\n• " + "a" * 40 + "\n…", text)


if __name__ == "__main__":
    unittest.main()
