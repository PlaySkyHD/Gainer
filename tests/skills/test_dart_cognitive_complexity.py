"""File selection and reporting of scripts/check_dart_cognitive_complexity.py.

The Dart driver is replaced by a fake here; the skill CI has no Dart SDK. The real metric,
syntax and limit tests run in tools/dart-complexity/test (Verify-Mobile.ps1, FlutterChecks).
"""

import contextlib
import io
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
check = load_script("check_dart_cognitive_complexity", ROOT / "scripts/check_dart_cognitive_complexity.py")

LIB = "apps/mobile/lib"
SOURCE = "void f() {}\n"


def git(repo, *args):
    subprocess.run(["git", *args], cwd=repo, check=True, capture_output=True, text=True)


def write(repo, relative, text=SOURCE):
    path = Path(repo, relative)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


class FakeDart:
    """Records the files sent to the driver and answers with a fixed result."""

    def __init__(self, violations=(), errors=(), returncode=0, stdout=None):
        self.violations = list(violations)
        self.errors = list(errors)
        self.returncode = returncode
        self.stdout = stdout
        self.paths = None

    def __call__(self, root, payload):
        self.paths = [entry["path"] for entry in json.loads(payload)["files"]]
        if self.stdout is not None:
            return self.returncode, self.stdout, "driver failed"
        output = {
            "checkedFiles": len(self.paths),
            "checkedDeclarations": len(self.paths),
            "violations": self.violations,
            "errors": self.errors,
        }
        return self.returncode, json.dumps(output), ""


class RepoTestCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.repo = os.path.realpath(self.tmp.name)
        git(self.repo, "init", "-q", "-b", "main")
        git(self.repo, "config", "user.email", "test@example.invalid")
        git(self.repo, "config", "user.name", "Test")
        git(self.repo, "config", "commit.gpgsign", "false")
        write(self.repo, f"{LIB}/kept.dart")
        write(self.repo, f"{LIB}/old_name.dart", "void renamed() {\n  print(1);\n  print(2);\n}\n")
        write(self.repo, f"{LIB}/removed.dart")
        write(self.repo, "README.md", "x\n")
        git(self.repo, "add", ".")
        git(self.repo, "commit", "-q", "-m", "base")
        git(self.repo, "branch", "base")

    def run_check(self, args, fake=None):
        fake = fake or FakeDart()
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = check.main(args, root=Path(self.repo), run_dart=fake)
        return code, out.getvalue(), err.getvalue(), fake


class DiffSelectionTests(RepoTestCase):
    def test_commits_index_worktree_and_new_files_are_selected(self):
        write(self.repo, f"{LIB}/committed.dart")
        git(self.repo, "add", ".")
        git(self.repo, "commit", "-q", "-m", "change")
        write(self.repo, f"{LIB}/staged.dart")
        git(self.repo, "add", f"{LIB}/staged.dart")
        write(self.repo, f"{LIB}/kept.dart", "void f() { print(1); }\n")
        write(self.repo, f"{LIB}/with space.dart")

        code, out, _, fake = self.run_check(["--base", "base"])

        self.assertEqual(0, code)
        self.assertEqual(
            [f"{LIB}/committed.dart", f"{LIB}/kept.dart", f"{LIB}/staged.dart", f"{LIB}/with space.dart"],
            sorted(fake.paths),
        )
        self.assertIn("4 Dateien geprüft", out)

    def test_rename_uses_new_path_and_deleted_files_are_skipped(self):
        git(self.repo, "mv", f"{LIB}/old_name.dart", f"{LIB}/new_name.dart")
        git(self.repo, "rm", "-q", f"{LIB}/removed.dart")
        git(self.repo, "commit", "-q", "-m", "rename")

        code, _, _, fake = self.run_check(["--base", "base"])

        self.assertEqual(0, code)
        self.assertEqual([f"{LIB}/new_name.dart"], fake.paths)

    def test_generated_tests_and_other_files_are_excluded(self):
        write(self.repo, f"{LIB}/model.g.dart")
        write(self.repo, f"{LIB}/platform/generated/api.dart")
        write(self.repo, f"{LIB}/notes.txt", "x\n")
        write(self.repo, "apps/mobile/test/widget_test.dart")
        write(self.repo, "tools/other.dart")
        write(self.repo, f"{LIB}/generated_names.dart")

        code, _, _, fake = self.run_check(["--base", "base"])

        self.assertEqual(0, code)
        self.assertEqual([f"{LIB}/generated_names.dart"], fake.paths)

    def test_empty_selection_says_so_without_calling_dart(self):
        fake = FakeDart()

        code, out, _, _ = self.run_check(["--base", "base"], fake)

        self.assertEqual(0, code)
        self.assertIsNone(fake.paths)
        self.assertIn("0 Dateien geprüft", out)

    def test_default_base_is_origin_main(self):
        git(self.repo, "update-ref", "refs/remotes/origin/main", "base")
        write(self.repo, f"{LIB}/new.dart")

        code, _, _, fake = self.run_check([])

        self.assertEqual(0, code)
        self.assertEqual([f"{LIB}/new.dart"], fake.paths)

    def test_invalid_base_fails_instead_of_checking_everything(self):
        fake = FakeDart()

        code, _, err, _ = self.run_check(["--base", "does-not-exist"], fake)

        self.assertEqual(2, code)
        self.assertIsNone(fake.paths)
        self.assertIn("does-not-exist", err)

    def test_option_like_base_is_not_a_git_option(self):
        code, _, err, _ = self.run_check(["--base=--output=/tmp/x"])

        self.assertEqual(2, code)
        self.assertIn("unbekannte Basis", err)

    def test_symlink_out_of_lib_is_an_error(self):
        outside = Path(self.repo, "outside.dart")
        outside.write_text(SOURCE, encoding="utf-8")
        os.symlink(outside, Path(self.repo, LIB, "link.dart"))
        fake = FakeDart()

        code, _, err, _ = self.run_check(["--base", "base"], fake)

        self.assertEqual(2, code)
        self.assertIsNone(fake.paths)
        self.assertIn("link.dart", err)


class AllModeTests(RepoTestCase):
    def test_all_checks_every_source_without_git_history(self):
        write(self.repo, f"{LIB}/platform/generated/api.dart")
        write(self.repo, f"{LIB}/model.g.dart")
        Path(self.repo, ".git", "HEAD").write_text("broken\n", encoding="utf-8")

        code, out, _, fake = self.run_check(["--all"])

        self.assertEqual(0, code)
        self.assertEqual([f"{LIB}/kept.dart", f"{LIB}/old_name.dart", f"{LIB}/removed.dart"], fake.paths)
        self.assertIn("3 Dateien geprüft", out)

    def test_all_rejects_directory_symlinks(self):
        outside = Path(self.repo, "outside")
        write(self.repo, "outside/hidden.dart")
        os.symlink(outside, Path(self.repo, LIB, "linked"))
        fake = FakeDart()

        code, _, err, _ = self.run_check(["--all"], fake)

        self.assertEqual(2, code)
        self.assertIsNone(fake.paths)
        self.assertIn("linked", err)

    @unittest.skipIf(os.name != "posix" or os.geteuid() == 0, "needs POSIX permissions without root")
    def test_all_reports_unreadable_directories(self):
        locked = Path(self.repo, LIB, "locked")
        write(self.repo, f"{LIB}/locked/hidden.dart")
        locked.chmod(0)
        self.addCleanup(locked.chmod, 0o755)
        fake = FakeDart()

        code, _, err, _ = self.run_check(["--all"], fake)

        self.assertEqual(2, code)
        self.assertIsNone(fake.paths)
        self.assertIn("locked", err)

    def test_byte_order_mark_is_not_sent_to_the_driver(self):
        Path(self.repo, LIB, "kept.dart").write_bytes(b"\xef\xbb\xbf" + SOURCE.encode())
        sources = check.read_sources(Path(self.repo), [f"{LIB}/kept.dart"])

        self.assertEqual(SOURCE, sources[0]["source"])

    def test_all_and_base_are_exclusive(self):
        err, root, fake = io.StringIO(), Path(self.repo), FakeDart()
        with contextlib.redirect_stderr(err), self.assertRaises(SystemExit) as raised:
            check.main(["--all", "--base", "base"], root=root, run_dart=fake)

        self.assertEqual(2, raised.exception.code)


class ReportTests(RepoTestCase):
    def test_violations_are_sorted_and_fail_with_exit_1(self):
        fake = FakeDart(
            violations=[
                {"path": f"{LIB}/removed.dart", "name": "b", "line": 3, "score": 16},
                {"path": f"{LIB}/kept.dart", "name": "C.m", "line": 9, "score": 19},
                {"path": f"{LIB}/kept.dart", "name": "a", "line": 2, "score": 17},
            ]
        )

        code, out, _, _ = self.run_check(["--all"], fake)

        self.assertEqual(1, code)
        lines = out.splitlines()
        self.assertEqual(
            [
                f"{LIB}/kept.dart:2: a – score 17 > 15",
                f"{LIB}/kept.dart:9: C.m – score 19 > 15",
                f"{LIB}/removed.dart:3: b – score 16 > 15",
            ],
            lines[:3],
        )
        self.assertIn("3 Dateien geprüft, 3 Verstöße", out)

    def test_driver_errors_dominate_violations(self):
        fake = FakeDart(
            violations=[{"path": f"{LIB}/kept.dart", "name": "a", "line": 2, "score": 17}],
            errors=[{"path": f"{LIB}/removed.dart", "message": "syntax error: x"}],
        )

        code, _, err, _ = self.run_check(["--all"], fake)

        self.assertEqual(2, code)
        self.assertIn(f"{LIB}/removed.dart: syntax error: x", err)

    def test_driver_failures_are_tool_errors(self):
        cases = {
            "exit": FakeDart(returncode=1, stdout=""),
            "not json": FakeDart(stdout="no json"),
            "wrong shape": FakeDart(stdout=json.dumps({"violations": []})),
            "wrong count": FakeDart(
                stdout=json.dumps({"checkedFiles": 1, "checkedDeclarations": 0, "violations": [], "errors": []})
            ),
            "bad violation": FakeDart(
                stdout=json.dumps(
                    {"checkedFiles": 3, "checkedDeclarations": 0, "violations": [{"path": 1}], "errors": []}
                )
            ),
        }
        for name, fake in cases.items():
            with self.subTest(name):
                code, out, _, _ = self.run_check(["--all"], fake)
                self.assertEqual(2, code)
                self.assertNotIn("Dateien geprüft", out)


class RunDartTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def test_missing_dart_is_a_tool_error(self):
        with (
            mock.patch.object(check.shutil, "which", return_value=None),
            self.assertRaisesRegex(check.CheckError, "dart"),
        ):
            check.run_dart(self.root, "{}")

    def test_missing_tool_setup_names_the_setup_command(self):
        with (
            mock.patch.object(check.shutil, "which", return_value="/usr/bin/dart"),
            self.assertRaisesRegex(check.CheckError, "--enforce-lockfile"),
        ):
            check.run_dart(self.root, "{}")

    def test_driver_runs_with_stdin_and_timeout(self):
        config = self.root / check.TOOL / ".dart_tool" / "package_config.json"
        config.parent.mkdir(parents=True)
        config.write_text("{}", encoding="utf-8")
        result = subprocess.CompletedProcess([], 0, stdout="out", stderr="err")
        with (
            mock.patch.object(check.shutil, "which", return_value="/usr/bin/dart"),
            mock.patch.object(check.subprocess, "run", return_value=result) as run,
        ):
            self.assertEqual((0, "out", "err"), check.run_dart(self.root, "{}"))

        args, kwargs = run.call_args
        self.assertEqual(["/usr/bin/dart", "check.dart"], args[0])
        self.assertEqual(self.root / check.TOOL, kwargs["cwd"])
        self.assertEqual("{}", kwargs["input"])
        self.assertIn("timeout", kwargs)

    def test_driver_timeout_is_a_tool_error(self):
        config = self.root / check.TOOL / ".dart_tool" / "package_config.json"
        config.parent.mkdir(parents=True)
        config.write_text("{}", encoding="utf-8")
        timeout = subprocess.TimeoutExpired(["dart"], 1)
        with (
            mock.patch.object(check.shutil, "which", return_value="/usr/bin/dart"),
            mock.patch.object(check.subprocess, "run", side_effect=timeout),
            self.assertRaisesRegex(check.CheckError, "Zeitlimit"),
        ):
            check.run_dart(self.root, "{}")


if __name__ == "__main__":
    unittest.main()
