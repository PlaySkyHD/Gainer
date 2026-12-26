"""Test selection and output of scripts/affected_flutter_tests.py against a temporary Git repository."""

import contextlib
import io
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/affected_flutter_tests.py"
affected = load_script("affected_flutter_tests", SCRIPT)

LIB = "apps/mobile/lib"
TEST = "apps/mobile/test"
X86 = ("Linux", "x86_64")
ARM = ("Linux", "aarch64")
BODY = "test/ui/body"
NUTRITION = "test/ui/nutrition"
SET_ROW_TEST = "test/ui/training/set_row_test.dart"
LABELS = f"{LIB}/ui/features/nutrition/labels.dart"
OTHER_NUTRITION_TEST = f"{TEST}/ui/nutrition/other_test.dart"
BASE = "--base"
COMMAND = "TZ=Europe/Berlin flutter test --reporter failures-only"


def git(repo, *args):
    subprocess.run(["git", *args], cwd=repo, check=True, capture_output=True, text=True)


def write(repo, relative, text="void f() {}\n"):
    path = Path(repo, relative)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def imports(*uris):
    return "".join(f"import '{uri}';\n" for uri in uris) + "void main() {}\n"


class RepoTestCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.repo = os.path.realpath(self.tmp.name)
        git(self.repo, "init", "-q", "-b", "main")
        git(self.repo, "config", "user.email", "test@example.invalid")
        git(self.repo, "config", "user.name", "Test")
        git(self.repo, "config", "commit.gpgsign", "false")
        files = {
            LABELS: "const a = 1;\n",
            f"{LIB}/ui/features/nutrition/sheet.dart": imports("labels.dart"),
            f"{LIB}/ui/features/cardio/cardio_screen.dart": imports("package:gainer_mobile/ui/core/theme.dart"),
            f"{LIB}/ui/core/theme.dart": "const t = 1;\n",
            f"{LIB}/data/model.dart": "part 'model.g.dart';\n",
            f"{LIB}/data/model.g.dart": "part of 'model.dart';\n",
            f"{LIB}/ui/training/set_row.dart": "const s = 1;\n",
            f"{LIB}/unused.dart": "const u = 1;\n",
            f"{TEST}/ui/nutrition/labels_test.dart": imports(
                "package:flutter_test/flutter_test.dart", "package:gainer_mobile/ui/features/nutrition/labels.dart"
            ),
            OTHER_NUTRITION_TEST: imports("dart:async"),
            f"{TEST}/ui/body/sheet_user_test.dart": imports("../../../lib/ui/features/nutrition/sheet.dart"),
            f"{TEST}/ui/training/set_row_test.dart": imports("package:gainer_mobile/ui/training/set_row.dart"),
            f"{TEST}/ui/training/other_training_test.dart": imports("package:gainer_mobile/ui/training/set_row.dart"),
            f"{TEST}/data/model_test.dart": imports("package:gainer_mobile/data/model.dart"),
            f"{TEST}/support/helper.dart": imports("package:gainer_mobile/data/model.dart"),
            f"{TEST}/domain/helper_user_test.dart": imports("../support/helper.dart"),
            f"{TEST}/mobile_shell_test.dart": imports("dart:core"),
            f"{TEST}/flutter_test_config.dart": imports("support/comparator.dart"),
            f"{TEST}/support/comparator.dart": "const c = 1;\n",
            "README.md": "x\n",
        }
        for relative, text in files.items():
            write(self.repo, relative, text)
        git(self.repo, "add", ".")
        git(self.repo, "commit", "-q", "-m", "base")
        git(self.repo, "branch", "base")

    def commit(self, message="change"):
        git(self.repo, "add", "-A")
        git(self.repo, "commit", "-q", "-m", message)

    def run_main(self, *args, platform_info=X86):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = affected.main([BASE, "base", *args], root=Path(self.repo), platform_info=platform_info)
        return code, out.getvalue().splitlines(), err.getvalue()

    def assert_selection(self, expected, platform_info=X86):
        code, lines, err = self.run_main(platform_info=platform_info)
        self.assertEqual(code, 0, err)
        self.assertEqual(lines[: len(expected)], expected)
        self.assertEqual(lines[-1], f"{COMMAND} {' '.join(expected)}")
        return lines


class SelectionTest(RepoTestCase):
    def test_direct_import_names_the_test_directory(self):
        write(self.repo, LABELS, "const a = 2;\n")
        self.commit()
        lines = self.assert_selection([BODY, NUTRITION])
        self.assertEqual(len(lines), 3)

    def test_user_one_level_up_in_another_directory(self):
        write(self.repo, f"{LIB}/ui/features/nutrition/sheet.dart", imports("labels.dart") + "const edit = 1;\n")
        git(self.repo, "add", "-A")  # staged only
        self.assert_selection([BODY])

    def test_core_change_runs_all_screens_in_background(self):
        write(self.repo, f"{LIB}/ui/core/theme.dart", "const t = 2;\n")  # unstaged
        expected = ["test/data/services/mobile_auth_controller_test.dart", "test/mobile_shell_test.dart", "test/ui"]
        code, lines, _ = self.run_main()
        self.assertEqual(code, 0)
        self.assertEqual(lines[:3], expected)
        self.assertEqual(lines[3], affected.BACKGROUND_HINT)
        self.assertEqual(lines[4], f"{COMMAND} {' '.join(expected)}")

    def test_untracked_file_and_its_importers(self):
        write(self.repo, f"{LIB}/ui/features/nutrition/new_widget.dart", "const n = 1;\n")
        write(
            self.repo,
            f"{TEST}/ui/nutrition/new_widget_test.dart",
            imports("../../../lib/ui/features/nutrition/new_widget.dart"),
        )
        self.assert_selection([NUTRITION])

    def test_training_tests_are_listed_as_files(self):
        write(self.repo, f"{LIB}/ui/training/set_row.dart", "const s = 2;\n")
        self.commit()
        self.assert_selection(["test/ui/training/other_training_test.dart", SET_ROW_TEST])

    def test_changed_training_test_alone(self):
        write(self.repo, f"{TEST}/ui/training/set_row_test.dart", imports("dart:io"))
        self.commit()
        self.assert_selection([SET_ROW_TEST])

    def test_no_dart_change(self):
        write(self.repo, "README.md", "y\n")
        write(self.repo, f"{LIB}/unused.dart", "const u = 2;\n")
        self.commit()
        code, lines, _ = self.run_main()
        self.assertEqual((code, lines), (0, [affected.NONE_AFFECTED]))

    def test_deleted_file_selects_tests_that_still_import_it(self):
        os.remove(Path(self.repo, LABELS))
        os.remove(Path(self.repo, OTHER_NUTRITION_TEST))
        self.commit()
        self.assert_selection([BODY, NUTRITION])

    def test_deleted_test_alone_selects_nothing(self):
        os.remove(Path(self.repo, OTHER_NUTRITION_TEST))
        self.commit()
        _, lines, _ = self.run_main()
        self.assertEqual(lines, [affected.NONE_AFFECTED])

    def test_part_file_counts_as_its_library(self):
        write(self.repo, f"{LIB}/data/model.g.dart", "part of 'model.dart';\nconst regenerated = 1;\n")
        self.commit()
        self.assert_selection(["test/data", "test/domain"])

    def test_test_helper_reaches_its_users(self):
        text = imports("package:gainer_mobile/data/model.dart") + "const edit = 1;\n"
        write(self.repo, f"{TEST}/support/helper.dart", text)
        self.commit()
        self.assert_selection(["test/domain"])

    def test_test_config_selects_its_directory(self):
        write(self.repo, f"{TEST}/ui/flutter_test_config.dart", "Future<void> testExecutable(f) => f();\n")
        _, lines, _ = self.run_main()
        self.assertEqual(lines[:2], ["test/ui", affected.BACKGROUND_HINT])

    def test_test_config_dependency_selects_its_directory(self):
        write(self.repo, f"{TEST}/support/comparator.dart", "const c = 2;\n")
        self.commit()
        _, lines, _ = self.run_main()
        self.assertEqual(lines[:2], ["test", affected.BACKGROUND_HINT])

    def test_off_reference_platform_excludes_goldens(self):
        write(self.repo, LABELS, "const a = 3;\n")
        _, lines, _ = self.run_main(platform_info=ARM)
        self.assertEqual(
            lines[-1],
            "TZ=Europe/Berlin flutter test --reporter failures-only --exclude-tags golden test/ui/body test/ui/nutrition",
        )


class CommentOnlyTest(RepoTestCase):
    """LABELS gets new content on the base branch; each test then changes it again."""

    def set_base(self, text):
        write(self.repo, LABELS, text)
        self.commit("base content")
        git(self.repo, "branch", "-f", "base")

    def assert_ignored(self, text):
        write(self.repo, LABELS, text)
        code, lines, err = self.run_main()
        self.assertEqual((code, lines), (0, [affected.NONE_AFFECTED]))
        self.assertEqual(err, f"nur Kommentare geändert: {LABELS}\n")

    def assert_counted(self, text):
        write(self.repo, LABELS, text)
        self.assert_selection([BODY, NUTRITION])
        self.assertEqual(self.run_main()[2], "")

    def test_comment_and_blank_lines_are_ignored(self):
        self.set_base("/// Alt.\nconst a = 1;\n")
        self.assert_ignored("/// Neu.\n///\n/// Mehr.\n\n  // Hinweis\nconst a = 1;\n")

    def test_committed_comment_change_is_ignored(self):
        write(self.repo, LABELS, "// Hinweis\nconst a = 1;\n")
        self.commit()
        self.assert_ignored("// Hinweis\nconst a = 1;\n")

    def test_other_changed_files_still_count(self):
        write(self.repo, f"{LIB}/ui/core/theme.dart", "// Hinweis\nconst t = 1;\n")
        write(self.repo, OTHER_NUTRITION_TEST, imports("dart:io"))
        self.assert_selection([NUTRITION])

    def test_code_change_next_to_a_comment_counts(self):
        self.assert_counted("// Hinweis\nconst a = 2;\n")

    def test_comment_behind_code_counts(self):
        self.assert_counted("const a = 1; // Hinweis\n")

    def test_multiline_strings_and_block_comments_count(self):
        for base, text in (
            ("const a = '''\n// x\n''';\n", "const a = '''\n// y\n''';\n"),
            ('const a = """\n// x\n""";\n', 'const a = """\n// y\n""";\n'),
            ("/*\n// */\nconst a = 1;\n", "/*\n// x\nconst a = 1;\n"),
        ):
            with self.subTest(base=base):
                self.set_base(base)
                self.assert_counted(text)

    def test_language_version_counts(self):
        self.assert_counted("// @dart = 3.0\nconst a = 1;\n")
        self.set_base("//@dart=3.0\nconst a = 1;\n")
        self.assert_counted("const a = 1;\n")

    def test_new_file_with_only_comments_counts(self):
        write(self.repo, f"{TEST}/ui/nutrition/new_test.dart", "// leer\n")
        self.assert_selection([NUTRITION])

    def test_file_that_is_not_utf8_counts(self):
        Path(self.repo, LABELS).write_bytes(b"// \xff\nconst a = 1;\n")
        self.assert_selection([BODY, NUTRITION])
        self.commit("base content")
        git(self.repo, "branch", "-f", "base")
        self.assert_counted("// x\nconst a = 1;\n")


class ErrorTest(RepoTestCase):
    def test_unknown_base_exits_2(self):
        code, lines, err = self.run_main(BASE, "does-not-exist")
        self.assertEqual((code, lines), (2, []))
        self.assertIn("unbekannte Basis", err)

    def test_option_like_base_is_not_a_git_option(self):
        code, _, err = self.run_main("--base=--output=/tmp/x")
        self.assertEqual(code, 2)
        self.assertIn("unbekannte Basis", err)

    def test_git_failure_exits_2(self):
        not_a_repo = tempfile.TemporaryDirectory()
        self.addCleanup(not_a_repo.cleanup)
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = affected.main([BASE, "main"], root=Path(not_a_repo.name), platform_info=X86)
        self.assertEqual(code, 2)
        self.assertIn("git cat-file fehlgeschlagen", err.getvalue())


class HelperTest(unittest.TestCase):
    def test_reference_platforms(self):
        self.assertTrue(affected.is_reference_platform(*X86))
        self.assertTrue(affected.is_reference_platform("Linux", "AMD64"))
        self.assertFalse(affected.is_reference_platform("Darwin", X86[1]))
        self.assertFalse(affected.is_reference_platform(*ARM))

    def test_condense_drops_paths_inside_selected_directories(self):
        targets = {"test/ui/nutrition/a_test.dart", "test/ui/training/b_test.dart", "test/data/c_test.dart"}
        fixed = {"test/ui", "test/data/services/d_test.dart"}
        self.assertEqual(affected.condense(targets, fixed), ["test/data", "test/ui"])

    def test_resolve_uri(self):
        self.assertEqual(affected.resolve_uri(f"{TEST}/a/b_test.dart", "../c.dart"), f"{TEST}/c.dart")
        self.assertEqual(affected.resolve_uri(f"{TEST}/a_test.dart", "package:gainer_mobile/x.dart"), f"{LIB}/x.dart")
        self.assertIsNone(affected.resolve_uri(f"{TEST}/a_test.dart", "package:flutter/material.dart"))

    def test_multiline_and_conditional_directives(self):
        with tempfile.TemporaryDirectory() as tmp:
            text = "import 'a.dart'\n    if (dart.library.io) 'b.dart'\n    show A;\nexport 'c.dart';\npart of 'lib.dart';\n"
            write(tmp, f"{LIB}/x.dart", text)
            found, parts = affected.read_directives(Path(tmp), f"{LIB}/x.dart")
        self.assertEqual(found, {f"{LIB}/a.dart", f"{LIB}/b.dart", f"{LIB}/c.dart"})
        self.assertEqual(parts, set())

    def test_unreadable_file_has_no_directives(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(affected.read_directives(Path(tmp), f"{LIB}/missing.dart"), (set(), set()))


class CommandLineTest(unittest.TestCase):
    def test_entry_point_prints_help(self):
        result = subprocess.run(
            [sys.executable, str(SCRIPT), "--help"], capture_output=True, text=True, timeout=60, check=False
        )
        self.assertEqual(result.returncode, 0)
        self.assertIn("--base", result.stdout)


if __name__ == "__main__":
    unittest.main()
