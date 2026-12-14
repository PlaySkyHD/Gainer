"""Tests of the Git hooks in .githooks (issue #922) and the OpenSpec CLI wrapper (issue #1025)."""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HOOK_DIR = ".githooks"
HOOKS = ROOT / HOOK_DIR
CLI = Path("tools/openspec/node_modules/.bin/openspec")
WRAPPER = Path("tools/openspec/openspec.sh")
INSTALL_HINT = "npm ci --ignore-scripts --prefix tools/openspec"
SPEC = "openspec/specs/sharing/spec.md"
VALIDATE = "validate --specs --strict telemetry=0"


def logged_calls(log: Path) -> list[str]:
    """Argument lines the fake CLI wrote, empty if it never ran."""
    if not log.exists():
        return []
    return log.read_text(encoding="utf-8").splitlines()


def copy_wrapper(repo: Path) -> None:
    """Puts the real OpenSpec wrapper into the temporary repository."""
    target = repo / WRAPPER
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / WRAPPER, target)


class GitHookTestCase(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.repo = Path(self._tmp.name)
        (self.repo / HOOK_DIR).mkdir()
        self.log = self.repo / "cli.log"

    def copy_hook(self, name: str) -> None:
        shutil.copy2(HOOKS / name, self.repo / HOOK_DIR / name)

    def write_executable(self, relative: Path, body: str) -> None:
        path = self.repo / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("#!/usr/bin/env bash\n" + body, encoding="utf-8")
        path.chmod(0o755)

    def fake_cli(self, exit_code: int) -> None:
        self.write_executable(
            CLI,
            f'echo "$* telemetry=${{OPENSPEC_TELEMETRY:-on}}" >> "{self.log}"\necho "Requirement text is very long (>500 characters)"\nexit {exit_code}\n',
        )

    def run_in_repo(self, *args: str) -> subprocess.CompletedProcess[str]:
        env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        return subprocess.run(list(args), cwd=self.repo, capture_output=True, text=True, check=False, env=env)


class CheckOpenSpecTest(GitHookTestCase):
    def setUp(self) -> None:
        super().setUp()
        self.copy_hook("check-openspec.sh")
        copy_wrapper(self.repo)

    def check(self, *files: str) -> subprocess.CompletedProcess[str]:
        return self.run_in_repo(".githooks/check-openspec.sh", *files)

    def test_failing_validation_fails_with_output_on_stderr(self) -> None:
        self.fake_cli(1)
        result = self.check("src/a.cs", SPEC)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(logged_calls(self.log), [VALIDATE])
        self.assertIn("very long", result.stderr)
        self.assertIn("fix the main specs before committing", result.stderr)
        self.assertEqual(result.stdout, "")

    def test_passing_validation_passes(self) -> None:
        self.fake_cli(0)
        result = self.check(SPEC)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(logged_calls(self.log), [VALIDATE])

    def test_files_outside_main_specs_do_not_call_the_cli(self) -> None:
        self.fake_cli(1)
        result = self.check("openspec/changes/x/tasks.md", "src/a.cs")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(logged_calls(self.log), [])

    def test_missing_cli_fails_with_install_hint(self) -> None:
        result = self.check(SPEC)
        self.assertEqual(result.returncode, 1)
        self.assertIn(INSTALL_HINT, result.stderr)


class OpenSpecWrapperTest(GitHookTestCase):
    """The wrapper sets the telemetry opt-out and finds the CLI from any working directory."""

    def setUp(self) -> None:
        super().setUp()
        copy_wrapper(self.repo)
        self.elsewhere = self.repo / "elsewhere"
        self.elsewhere.mkdir()

    def run_wrapper(self, *args: str) -> subprocess.CompletedProcess[str]:
        env = {k: v for k, v in os.environ.items() if k != "OPENSPEC_TELEMETRY"}
        return subprocess.run(
            [str(self.repo / WRAPPER), *args], cwd=self.elsewhere, capture_output=True, text=True, check=False, env=env
        )

    def test_passes_arguments_exit_code_and_opt_out_from_other_directory(self) -> None:
        self.fake_cli(3)
        result = self.run_wrapper("validate", "--specs", "--strict")
        self.assertEqual(result.returncode, 3)
        self.assertEqual(logged_calls(self.log), [VALIDATE])
        self.assertIn("very long", result.stdout)

    def test_keeps_arguments_with_spaces_intact(self) -> None:
        self.write_executable(CLI, f'printf "%s|" "$@" >> "{self.log}"\n')
        result = self.run_wrapper("show", "a b", "")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(logged_calls(self.log), ["show|a b||"])

    def test_relative_call_ignores_cdpath(self) -> None:
        self.fake_cli(0)
        decoy = self.repo / "decoy"
        decoy_log = self.repo / "decoy.log"
        decoy_cli = decoy / CLI
        decoy_cli.parent.mkdir(parents=True)
        decoy_cli.write_text(f'#!/usr/bin/env bash\necho decoy >> "{decoy_log}"\n', encoding="utf-8")
        decoy_cli.chmod(0o755)
        env = {k: v for k, v in os.environ.items() if k != "OPENSPEC_TELEMETRY"} | {"CDPATH": f"{decoy}:.:"}
        result = subprocess.run(
            [str(WRAPPER), "validate", "--specs", "--strict"],
            cwd=self.repo,
            capture_output=True,
            text=True,
            check=False,
            env=env,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(logged_calls(self.log), [VALIDATE])
        self.assertEqual(logged_calls(decoy_log), [])

    def test_missing_cli_fails_with_install_hint(self) -> None:
        result = self.run_wrapper("validate")
        self.assertEqual(result.returncode, 1)
        self.assertIn(INSTALL_HINT, result.stderr)
        self.assertEqual(result.stdout, "")


class HookTest(GitHookTestCase):
    """Runs the real hooks in a temporary repository with fake check scripts."""

    def setUp(self) -> None:
        super().setUp()
        for name in ("pre-commit", "pre-push", "check-openspec.sh"):
            self.copy_hook(name)
        copy_wrapper(self.repo)
        self.git("init", "-q", "-b", "main")
        for key, value in (("user.email", "test@example.com"), ("user.name", "Test"), ("commit.gpgsign", "false")):
            self.git("config", key, value)

    def git(self, *args: str) -> None:
        result = self.run_in_repo("git", *args)
        self.assertEqual(result.returncode, 0, result.stderr)

    def fake_format(self, exit_code: int) -> None:
        self.write_executable(
            Path(".githooks/check-format.sh"),
            f'echo "format: $*" >&2\nexit {exit_code}\n',
        )

    def add_spec(self) -> None:
        spec = self.repo / SPEC
        spec.parent.mkdir(parents=True, exist_ok=True)
        spec.write_text("# spec\n", encoding="utf-8")
        self.git("add", SPEC)

    def test_pre_commit_reports_format_and_spec_failures(self) -> None:
        self.fake_format(1)
        self.fake_cli(1)
        self.add_spec()
        result = self.run_in_repo(".githooks/pre-commit")
        self.assertEqual(result.returncode, 1)
        self.assertIn("format: openspec/specs/sharing/spec.md", result.stderr)
        self.assertIn("openspec validate --specs --strict failed", result.stderr)

    def test_pre_commit_passes_when_both_checks_pass(self) -> None:
        self.fake_format(0)
        self.fake_cli(0)
        self.add_spec()
        result = self.run_in_repo(".githooks/pre-commit")
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_pre_push_fails_for_branch_with_invalid_spec(self) -> None:
        self.fake_format(0)
        self.fake_cli(1)
        (self.repo / "README").write_text("base\n", encoding="utf-8")
        self.git("add", "README")
        self.git("commit", "-q", "--no-verify", "-m", "base")
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")
        self.add_spec()
        self.git("commit", "-q", "--no-verify", "-m", "spec")
        result = self.run_in_repo(".githooks/pre-push")
        self.assertEqual(result.returncode, 1)
        self.assertEqual(logged_calls(self.log), [VALIDATE])


if __name__ == "__main__":
    unittest.main()
