"""scripts/move_spec_requirement.py (#1344): move one requirement within a main spec."""

import contextlib
import io
import os
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import move_spec_requirement  # noqa: E402

HEAD = "# demo Specification\n\n## Purpose\nZweck  \n\n## Requirements\n"


def requirement(name, extra=""):
    return f"### Requirement: {name}\nText {name} SHALL.\n{extra}\n#### Scenario: Fall {name}\n- **THEN** {name}\n"


A, B, C, D = (requirement(name) for name in ("Eins", "Zwei", "Drei", "Vier"))


class MoveSpecRequirementTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.spec = Path(temp.name, "openspec/specs/demo/spec.md")
        self.spec.parent.mkdir(parents=True)
        self.addCleanup(os.chdir, os.getcwd())
        os.chdir(temp.name)

    def move(self, content, name, after, capability="demo"):
        self.spec.write_bytes(content.encode())
        return self.run_main(capability, "--move", name, "--after", after)

    def run_main(self, *argv):
        stderr = io.StringIO()
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(stderr):
            code = move_spec_requirement.main(list(argv))
        return code, stderr.getvalue()

    def assert_moved(self, content, name, after, expected):
        self.assertEqual((0, ""), self.move(content, name, after))
        self.assertEqual(expected, self.spec.read_bytes().decode())

    def assert_rejected(self, content, name, after, message, capability="demo"):
        code, stderr = self.move(content, name, after, capability)
        self.assertEqual(1, code)
        self.assertIn(message, stderr)
        self.assertEqual(content, self.spec.read_bytes().decode())

    def test_moves_from_the_end_of_the_file(self):
        self.assert_moved(HEAD + "\n".join((A, B, C)), " Drei ", "Eins", HEAD + "\n".join((A, C, B)))

    def test_moves_from_the_middle_in_both_directions(self):
        content = HEAD + "\n".join((A, B, C, D))
        self.assert_moved(content, "Drei", "Eins", HEAD + "\n".join((A, C, B, D)))
        self.assert_moved(content, "Zwei", "Vier", HEAD + "\n".join((A, C, D, B)))

    def test_sets_one_blank_line_around_the_block_and_one_final_newline(self):
        content = HEAD + A + B + "\n\n" + C.rstrip("\n")
        self.assert_moved(content, "Drei", "Eins", HEAD + "\n".join((A, C, B)))

    def test_keeps_a_following_section_behind_the_block(self):
        content = HEAD + "\n".join((A, B, "## Notes\nRest\n", C))
        self.assert_moved(content, "Drei", "Zwei", HEAD + "\n".join((A, B, C, "## Notes\nRest\n")))

    def test_ends_the_block_at_every_form_of_a_heading(self):
        for heading in ("##\tNotes", "  ## Notes", "##", "###", "###Requirement: Notes"):
            with self.subTest(heading=heading):
                notes = f"{heading}\nRest\n"
                content = HEAD + "\n".join((A, B, notes, C))
                self.assert_moved(content, "Zwei", "Drei", HEAD + "\n".join((A, notes, C, B)))

    def test_leaves_a_block_that_is_already_there(self):
        content = HEAD + "\n".join((A, B, C)) + "\n\n"
        self.assert_moved(content, "Zwei", "Eins", content)

    def test_ignores_headings_in_code_blocks(self):
        fenced = requirement("Eins", "\n````md\n```\n### Requirement: Drei\n## Titel\n```\n````\n")
        self.assert_moved(HEAD + "\n".join((fenced, B, C)), "Drei", "Eins", HEAD + "\n".join((fenced, C, B)))

    def test_rejects_missing_duplicate_and_equal_names(self):
        content = HEAD + "\n".join((A, B, B))
        self.assert_rejected(content, "Fehlt", "Eins", "fehlt")
        self.assert_rejected(content, "Eins", "eins", "fehlt")
        self.assert_rejected(content, "Zwei", "Eins", "2-mal")
        self.assert_rejected(content, "Eins", "Zwei", "2-mal")
        self.assert_rejected(content, "Eins", " Eins", "gleich")

    def test_rejects_an_invalid_capability(self):
        for capability in ("../demo", "Demo", "", "demo\n"):
            with self.subTest(capability=capability):
                self.assert_rejected(HEAD + "\n".join((A, B, C)), "Drei", "Eins", "Capability", capability)

    def test_rejects_a_spec_outside_the_specs_directory(self):
        outside = Path("outside")
        outside.mkdir()
        target = outside / "spec.md"
        target.write_text(HEAD + "\n".join((A, B, C)), encoding="utf-8")
        Path("openspec/specs/link").symlink_to(outside.resolve())
        before = target.read_bytes()

        code, stderr = self.run_main("link", "--move", "Drei", "--after", "Eins")

        self.assertEqual(1, code)
        self.assertIn("openspec/specs", stderr)
        self.assertEqual(before, target.read_bytes())

    def test_rejects_a_linked_specs_directory_outside_the_working_directory(self):
        self.spec.write_text(HEAD + "\n".join((A, B, C)), encoding="utf-8")
        Path("inner/openspec").mkdir(parents=True)
        Path("inner/openspec/specs").symlink_to(Path("openspec/specs").resolve())
        before = self.spec.read_bytes()
        os.chdir("inner")

        code, stderr = self.run_main("demo", "--move", "Drei", "--after", "Eins")

        self.assertEqual(1, code)
        self.assertIn("openspec/specs", stderr)
        self.assertEqual(before, self.spec.read_bytes())

    def test_moves_a_name_the_console_cannot_show(self):
        arrow = requirement("C → ü")
        self.spec.write_text(HEAD + "\n".join((A, B, arrow)), encoding="utf-8")
        with contextlib.redirect_stdout(io.TextIOWrapper(io.BytesIO(), encoding="ascii")):
            code = move_spec_requirement.main(["demo", "--move", "C → ü", "--after", "Eins"])
        self.assertEqual(0, code)
        self.assertEqual(HEAD + "\n".join((A, arrow, B)), self.spec.read_text(encoding="utf-8"))

    def test_rejects_a_missing_file_and_missing_arguments(self):
        self.assertEqual(1, self.run_main("other", "--move", "Drei", "--after", "Eins")[0])
        self.assertFalse(Path("openspec/specs/other").exists())
        self.assertEqual(1, self.run_main("demo", "--move", "Drei")[0])


if __name__ == "__main__":
    unittest.main()
