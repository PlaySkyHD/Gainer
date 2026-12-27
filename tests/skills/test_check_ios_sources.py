"""Every Swift file of the iOS app must be compiled by an Xcode Sources phase and have no empty function."""

import io
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
check_ios_sources = load_script("check_ios_sources", ROOT / "scripts/check_ios_sources.py")


PROJECT = """
A1 /* Known.swift in Sources */ = {isa = PBXBuildFile; fileRef = B1; };
A2 /* New.swift in Sources */ = {isa = PBXBuildFile; fileRef = B2; };
C1 /* Sources */ = {
    isa = PBXSourcesBuildPhase;
    files = (
        A1 /* Known.swift in Sources */,
    );
};
"""


class CheckIosSourcesTests(unittest.TestCase):
    def test_repository_project_lists_every_swift_file(self):
        self.assertEqual(check_ios_sources.main(), 0)

    def test_reports_file_missing_from_sources_phase_and_ignores_pods(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "Runner").mkdir()
            (root / "Pods").mkdir()
            (root / "Runner/Known.swift").write_text("")
            (root / "Runner/New.swift").write_text("")
            (root / "Pods/Vendor.swift").write_text("")
            project = PROJECT

            missing = check_ios_sources.missing_sources(root, project)

        self.assertEqual([path.name for path in missing], ["New.swift"])

    def test_reports_line_of_opening_brace_of_empty_functions(self):
        cases = {
            "single line": ("func a() {}", [1]),
            "multi-line signature and body": ("func a(\n    b: Int\n) async\n{\n\n}\n", [4]),
            "empty default closure": ("func a(b: () -> Void = {}) {}", [1]),
            "default closure with code": ("\nfunc a(b: () -> Int = { 1 }) { }", [2]),
            "bracket in a string of a default closure": ('func a(b: () -> Void = { print(")") }) {}', [1]),
            "bracket after an escaped quote": ('func a(b: String = "\\"(") {}', [1]),
            "bracket in a multi-line string": ('func a(b: String = """\n    "(\n    """) {}', [3]),
            "bracket in a line comment": ("func a(\n    b: Int // 1) first\n) {}", [3]),
            "bracket in a block comment": ("func a(b: Int /* ( */) {}", [1]),
            "operator": ("static func == (a: A, b: A) {}", [1]),
        }
        for name, (text, lines) in cases.items():
            with self.subTest(name):
                self.assertEqual(check_ios_sources.empty_function_lines(text), lines)

    def test_accepts_explained_bodies_and_other_empty_braces(self):
        cases = {
            "line comment": "func a() {\n    // Nothing to stop.\n}",
            "block comment": "func a() { /* Nothing to stop. */ }",
            "default closure before code": "func a(b: () -> Void = {}) { b() }",
            "init": "init() {}",
            "deinit": "deinit {}",
            "closure argument": "func a() { run(done: {}) }",
            "protocol requirement": "protocol P {\n    func a()\n}\nextension Q: P {}",
            "braces in a comment before the body": "func a() // Not {}\n{ b() }",
            "func in a comment line": "/// Replaces the func of the parent.\nextension Q: P {}",
        }
        for name, text in cases.items():
            with self.subTest(name):
                self.assertEqual(check_ios_sources.empty_function_lines(text), [])

    def test_main_names_empty_function_and_skips_generated_files(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            ios = root / "ios"
            ios.mkdir()
            (ios / "Known.swift").write_text("struct A {\n    func a() {}\n}\n", encoding="utf-8")
            (ios / "Api.g.swift").write_text("func b() {}\n", encoding="utf-8")
            project = root / "project.pbxproj"
            entry = "        A1 /* Known.swift in Sources */,\n"
            generated = "        A3 /* Api.g.swift in Sources */,\n"
            project.write_text(PROJECT.replace(entry, entry + generated), encoding="utf-8")
            output = io.StringIO()

            with (
                mock.patch.multiple(check_ios_sources, ROOT=root, IOS=ios, PROJECT=project),
                redirect_stdout(output),
            ):
                code = check_ios_sources.main()

        self.assertEqual(code, 1)
        self.assertIn(f"{Path('ios/Known.swift')}:2: empty function (Sonar swift:S1186)", output.getvalue())
        self.assertIn("Say in a comment inside the body", output.getvalue())
        self.assertNotIn("Api.g.swift", output.getvalue())


if __name__ == "__main__":
    unittest.main()
