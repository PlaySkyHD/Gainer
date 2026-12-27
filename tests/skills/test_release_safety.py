"""Tests of scripts/Test-ReleaseSafety.ps1: which files the repository policy and the artifact check read (#1288)."""

import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = "scripts/Test-ReleaseSafety.ps1"
FORBIDDEN = '{"dependency": "langchain"}\n'
DEPENDENCY_LABEL = "Forbidden MVP RAG/vector dependency in"
MEDIA_LABEL = "Unapproved exercise/media asset in"
LINUX_NAMES = "needs file names that are not UTF-8 or differ only in case"


def clean_env() -> dict[str, str]:
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    # Without color codes, which would split the searched text.
    env["NO_COLOR"] = "1"
    return env


@unittest.skipUnless(shutil.which("pwsh"), "pwsh is not installed")
class ReleaseSafetyTest(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.repo = Path(self._tmp.name) / "repo"
        self.write(SCRIPT, (ROOT / SCRIPT).read_text(encoding="utf-8"))
        self.write("src/App.cs", "class App;\n")
        self.write(".gitignore", "graphify-out/\nartifacts/\n")

    def git(self, *args: str) -> None:
        subprocess.run(["git", *args], cwd=self.repo, check=True, env=clean_env(), capture_output=True)

    def write(self, relative: str, body: str = "x\n") -> Path:
        path = self.repo / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(body, encoding="utf-8")
        return path

    def check(self, *args: str) -> tuple[int, str]:
        command = ["pwsh", "-NoProfile", "-File", SCRIPT, *args]
        result = subprocess.run(
            command, cwd=self.repo, env=clean_env(), capture_output=True, encoding="utf-8", check=False
        )
        return result.returncode, result.stdout + result.stderr

    def assert_policy_passes(self) -> None:
        code, output = self.check("-CheckRepositoryPolicy")
        self.assertEqual(code, 0, output)

    def assert_policy_reports(self, finding: str) -> None:
        code, output = self.check("-CheckRepositoryPolicy")
        self.assertNotEqual(code, 0, output)
        self.assertIn(finding, output)

    def test_ignored_files_do_not_count(self) -> None:
        self.git("init", "-q")
        self.write("graphify-out/cache/graph.json", FORBIDDEN)
        self.write("graphify-out/clip.mp4")
        self.assert_policy_passes()

    def test_violations_in_repository_files_fail(self) -> None:
        self.git("init", "-q")
        cases = (
            ("bin/Tracked App.csproj", FORBIDDEN, True, DEPENDENCY_LABEL),
            ("Übung neu.json", FORBIDDEN, False, DEPENDENCY_LABEL),
            ("assets/Clip.MP4", "x\n", False, MEDIA_LABEL),
        )
        for relative, body, tracked, label in cases:
            with self.subTest(relative):
                path = self.write(relative, body)
                if tracked:
                    self.git("add", relative)
                self.assert_policy_reports(f"{label} {relative}")
                # Also leaves a deleted file in the index, which the next case must survive.
                path.unlink()

    @unittest.skipIf(os.name == "nt", "Windows does not allow these file names")
    def test_unusual_file_names_are_checked(self) -> None:
        self.git("init", "-q")
        # Git lists new files first, so each case is the first path of the output (byte order mark).
        self.git("add", "-A")
        cases = (
            ("a\\b.json", FORBIDDEN, DEPENDENCY_LABEL),
            ("a\rb.json", FORBIDDEN, DEPENDENCY_LABEL),
            ("a\\b.MP4", "x\n", MEDIA_LABEL),
            ("a\rb.MP4", "x\n", MEDIA_LABEL),
            ("\ufeffa.json", FORBIDDEN, DEPENDENCY_LABEL),
            ("\ufeffa.MP4", "x\n", MEDIA_LABEL),
        )
        for relative, body, label in cases:
            with self.subTest(ascii(relative)):
                path = self.write(relative, body)
                self.assert_policy_reports(label)
                path.unlink()

    @unittest.skipUnless(sys.platform == "linux", LINUX_NAMES)
    def test_undecodable_file_name_fails_the_check(self) -> None:
        self.git("init", "-q")
        self.write(os.fsdecode(b"a\xffb.json"), FORBIDDEN)
        code, output = self.check("-CheckRepositoryPolicy")
        self.assertNotEqual(code, 0, output)

    def test_deleted_file_still_in_the_index_is_skipped(self) -> None:
        self.git("init", "-q")
        path = self.write("gone.json", FORBIDDEN)
        self.git("add", "gone.json")
        path.unlink()
        self.assert_policy_passes()

    @unittest.skipUnless(sys.platform == "linux", LINUX_NAMES)
    def test_deleted_files_are_told_apart_by_their_exact_name(self) -> None:
        self.git("init", "-q")
        undecodable = self.write(os.fsdecode(b"gone\xff.json"))
        upper_case = self.write("Case.json")
        self.git("add", "-A")
        undecodable.unlink()
        upper_case.unlink()
        self.assert_policy_passes()
        self.write("case.json", FORBIDDEN)
        self.assert_policy_reports(f"{DEPENDENCY_LABEL} case.json")

    def test_failing_git_fails_the_check(self) -> None:
        self.assert_policy_reports("git ls-files failed with exit code 128")

    def test_artifact_check_reads_ignored_directory(self) -> None:
        self.git("init", "-q")
        self.write("artifacts/api/appsettings.json", "sk-" + "a" * 32 + "\n")
        code, output = self.check("-ArtifactPaths", "artifacts/api")
        self.assertNotEqual(code, 0, output)
        self.assertIn("Possible OpenAI secret in artifacts/api/appsettings.json", output)


if __name__ == "__main__":
    unittest.main()
