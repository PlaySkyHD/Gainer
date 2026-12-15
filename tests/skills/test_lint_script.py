"""Tests of scripts/lint.sh: missing tools, the file selection, the cd-cdpath, sonar-python and spec-blank-lines checks.

Issues: #974, #990, #1057, #1055, #1080.
"""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ("ruff", "mypy", "complexipy", "shellcheck", "actionlint", "zizmor")
INSTALL = "python3 -m venv .venv-lint && .venv-lint/bin/pip install --require-hashes -r tools/lint/requirements.txt"
SYSTEM_PROGRAMS = ("awk", "bash", "git", "python3")


def git_env() -> dict[str, str]:
    return {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}


class LintScriptTest(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        base = Path(self._tmp.name)
        self.repo = base / "repo"
        self.log = base / "calls.log"
        # PATH with only the programs lint.sh needs besides the lint tools.
        self.system_bin = base / "system-bin"
        self.system_bin.mkdir()
        for program in SYSTEM_PROGRAMS:
            found = shutil.which(program)
            self.assertIsNotNone(found, program)
            (self.system_bin / program).symlink_to(str(found))
        self.repo.mkdir()
        self.git("init", "-q")
        shutil.copy2(ROOT / ".gitignore", self.repo / ".gitignore")
        self.write("scripts/lint.sh", (ROOT / "scripts/lint.sh").read_text(encoding="utf-8"), executable=True)
        self.write("scripts/check_skill_layers.py", "print('skill layers ok')\n")
        sonar = (ROOT / "scripts/check_sonar_python.py").read_text(encoding="utf-8")
        self.write("scripts/check_sonar_python.py", sonar)
        self.write("scripts/kept.py", "x = 1\n")
        self.write("scripts/gone.py", "y = 2\n")
        self.git("add", "-A")
        self.git("-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit", "-qm", "init")

    def git(self, *args: str) -> None:
        subprocess.run(["git", *args], cwd=self.repo, check=True, env=git_env(), capture_output=True)

    def write(self, relative: str, body: str, *, executable: bool = False) -> Path:
        path = self.repo / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(body, encoding="utf-8")
        if executable:
            path.chmod(0o755)
        return path

    def stub_tools(self, directory: Path, failing: str = "") -> None:
        directory.mkdir(parents=True, exist_ok=True)
        for tool in TOOLS:
            stub = directory / tool
            exit_code = 1 if tool == failing else 0
            stub.write_text(
                f'#!/usr/bin/env bash\necho "{tool} $*" >> "{self.log}"\nexit {exit_code}\n', encoding="utf-8"
            )
            stub.chmod(0o755)

    def calls(self, tool: str) -> list[list[str]]:
        if not self.log.exists():
            return []
        lines = self.log.read_text(encoding="utf-8").splitlines()
        return [line.split()[1:] for line in lines if line.split()[0] == tool]

    def run_lint(self, *path_dirs: Path) -> subprocess.CompletedProcess[str]:
        env = git_env()
        env["PATH"] = os.pathsep.join(str(d) for d in (*path_dirs, self.system_bin))
        return subprocess.run(["scripts/lint.sh"], cwd=self.repo, capture_output=True, text=True, check=False, env=env)

    def test_missing_tools_exit_2_with_install_command(self) -> None:
        result = self.run_lint()
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertIn(INSTALL, result.stderr)
        self.assertIn("Missing lint tools: " + " ".join(TOOLS), result.stderr)
        self.assertNotIn("Failed:", result.stdout + result.stderr)
        self.assertFalse(self.log.exists())

    def test_one_missing_tool_is_named(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        (tools / "zizmor").unlink()
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertIn("Missing lint tools: zizmor\n", result.stderr)
        self.assertEqual(self.calls("ruff"), [])

    def test_new_files_are_checked_but_not_ignored_or_deleted_ones(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        self.write("scripts/new.py", "z = 3\n")
        self.write("scripts/new.sh", "#!/usr/bin/env bash\n")
        # Git quotes non-ASCII paths unless read NUL-separated.
        self.write("scripts/neu-ü.py", "v = 5\n")
        # A leading dash would read as an option.
        self.write("-dash.py", "u = 6\n")
        # Mypy reads a leading @ as a file of arguments.
        self.write("@at.py", "t = 7\n")
        self.write("graphify-out/ignored.py", "w = 4\n")
        (self.repo / "scripts/gone.py").unlink()
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        ruff_check = self.calls("ruff")[0]
        self.assertEqual(ruff_check[:2], ["check", "--force-exclude"])
        self.assertEqual(
            sorted(ruff_check[2:]),
            [
                "./-dash.py",
                "./@at.py",
                "./scripts/check_skill_layers.py",
                "./scripts/check_sonar_python.py",
                "./scripts/kept.py",
                "./scripts/neu-ü.py",
                "./scripts/new.py",
            ],
        )
        self.assertEqual(sorted(self.calls("mypy")[0]), sorted(ruff_check[2:]))
        self.assertEqual(sorted(self.calls("shellcheck")[0]), ["./scripts/lint.sh", "./scripts/new.sh"])

    def test_failing_tool_is_a_finding_with_exit_1(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools, failing="mypy")
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("Failed: mypy", result.stderr)
        self.assertNotIn("Missing lint tools", result.stderr)

    def test_command_substitution_with_bare_cd_is_a_finding(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        body = '#!/usr/bin/env bash\nx="$(cd foo && pwd)"\ny="$(\n  cd foo && pwd)"\nz=`cd foo && pwd`\nw="$(\n  # comment\n\n  cd foo && pwd)"\n'
        self.write("scripts/bad.sh", body)
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        for line in (2, 4, 5, 9):
            self.assertIn(f"./scripts/bad.sh:{line}:", result.stdout)
        self.assertIn("Failed: cd-cdpath", result.stderr)

    def test_command_substitution_with_empty_cdpath_and_comments_pass(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        body = '#!/usr/bin/env bash\n  # x="$(cd foo && pwd)"\nx="$(CDPATH=\'\' cd -- foo && pwd)"\ny="$(\n  CDPATH=\'\' cd -- foo && pwd)"\n'
        self.write("scripts/good.sh", body)
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("== cd-cdpath", result.stdout)

    def test_heading_right_after_scenario_line_in_main_spec_is_a_finding(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        body = "# demo\n\n## Requirements\n\n### Requirement: Alpha\nText.\n\n#### Scenario: A\n- **THEN** a\n### Requirement: Beta\n"
        self.write("openspec/specs/demo/spec.md", body)
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("./openspec/specs/demo/spec.md:10: ### Requirement: Beta", result.stdout)
        self.assertIn("Failed: spec-blank-lines", result.stderr)

    def test_heading_in_first_line_code_block_or_after_blank_line_passes(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        body = "## Purpose\nText.\n```\nText.\n## Requirement: in code\n```\n\n### Requirement: Alpha\n \n#### Scenario: A\n"
        self.write("openspec/specs/demo/spec.md", body)
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("== spec-blank-lines", result.stdout)

    def test_code_block_state_and_first_line_are_per_file(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        self.write("openspec/specs/a/spec.md", "# a\n\n```\nopen\n")
        self.write("openspec/specs/b/spec.md", "## Purpose\nText.\n## Requirements\n")
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("./openspec/specs/b/spec.md:3: ## Requirements", result.stdout)
        # Line 1 follows the last line of the previous file, which is not blank.
        self.assertNotIn("./openspec/specs/b/spec.md:1:", result.stdout)
        self.assertIn("Failed: spec-blank-lines", result.stderr)

    def test_markdown_outside_main_specs_is_not_checked_for_blank_lines(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        body = "Text.\n### Requirement: Beta\n"
        self.write("openspec/changes/x/specs/demo/spec.md", body)
        self.write("openspec/specs/demo/notes.md", body)
        self.write("openspec/specs/demo/examples/spec.md", body)
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("== spec-blank-lines", result.stdout)

    def test_raising_fixture_call_in_assert_raises_block_is_a_finding(self) -> None:
        tools = Path(self._tmp.name) / "tools"
        self.stub_tools(tools)
        body = "import unittest\n\n\nclass T(unittest.TestCase):\n    def test_x(self):\n"
        body += '        with self.assertRaisesRegex(ValueError, "x"):\n            run(snapshot("a"))\n'
        self.write("tests/skills/test_tmp_s5778.py", body)
        result = self.run_lint(tools)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("./tests/skills/test_tmp_s5778.py:6: 2 calls in assertRaises block (python:S5778)", result.stdout)
        self.assertIn("Failed: sonar-python", result.stderr)

    def test_tools_in_venv_lint_are_found_without_path_change(self) -> None:
        self.stub_tools(self.repo / ".venv-lint/bin")
        result = self.run_lint()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(len(self.calls("zizmor")), 1)
        status = subprocess.run(
            ["git", "status", "--porcelain"], cwd=self.repo, capture_output=True, text=True, check=True, env=git_env()
        )
        self.assertNotIn(".venv-lint", status.stdout)

    def test_repository_ignores_venv_lint(self) -> None:
        result = subprocess.run(
            ["git", "check-ignore", "-v", ".venv-lint/x"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
            env=git_env(),
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(result.stdout.startswith(".gitignore:"), result.stdout)


if __name__ == "__main__":
    unittest.main()
