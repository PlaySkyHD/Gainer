"""Static contract of .github/workflows/goldens.yml, read as text without PyYAML (AC 4 of #598)."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / ".github/workflows/goldens.yml").read_text()


def top_level(key):
    """Body of a top-level YAML key up to the next top-level key."""
    match = re.search(rf"(?ms)^{key}:\n(.*?)(?=^\S)", SOURCE + "\nend:\n")
    return match.group(1) if match else None


class GoldensWorkflowTests(unittest.TestCase):
    def test_only_manual_dispatch_without_inputs(self):
        self.assertIn("\non:\n  workflow_dispatch:\n\n", SOURCE)
        self.assertEqual("  workflow_dispatch:\n\n", top_level("on"))
        self.assertNotIn("inputs:", SOURCE)

    def test_read_only_without_secrets(self):
        self.assertEqual("  contents: read\n\n", top_level("permissions"))
        self.assertEqual(1, SOURCE.count("permissions:"))
        self.assertNotIn("secrets.", SOURCE)

    def test_actions_pinned_to_full_sha(self):
        uses = re.findall(r"(?m)^\s+(?:- )?uses: (\S+)", SOURCE)
        self.assertTrue(uses)
        for ref in uses:
            if ref.startswith("./"):
                continue
            self.assertRegex(ref, r"^[\w.-]+/[\w./-]+@[0-9a-f]{40}$")

    def test_checkout_uses_triggering_ref(self):
        checkout = SOURCE.split("uses: actions/checkout@", 1)[1].split("\n      - name:", 1)[0]
        self.assertNotIn("ref:", checkout)

    def test_generates_and_stages_goldens(self):
        self.assertIn("run: flutter test --update-goldens --tags golden\n", SOURCE)
        self.assertIn("TZ: Europe/Berlin", SOURCE)
        self.assertIn('python3 scripts/stage_changed_goldens.py "$RUNNER_TEMP/goldens"', SOURCE)
        self.assertIn("Keine neuen oder geänderten Goldens", SOURCE)

    def test_uploads_single_path_artifact_only_with_files(self):
        upload = SOURCE.split("      - name: Upload goldens\n", 1)[1]
        self.assertIn("if: steps.stage.outputs.found == 'true'\n", upload)
        self.assertIn("uses: actions/upload-artifact@", upload)
        self.assertIn("          name: goldens\n", upload)
        paths = re.findall(r"(?m)^          path: (.*)$", upload)
        self.assertEqual(["${{ runner.temp }}/goldens"], paths)
        self.assertNotIn("path: |", upload)
        self.assertIn("if-no-files-found: error", upload)
        self.assertIn("retention-days: 7", upload)


if __name__ == "__main__":
    unittest.main()
