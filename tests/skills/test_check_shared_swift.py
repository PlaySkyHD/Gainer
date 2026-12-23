"""scripts/check_shared_swift.sh: list checks, tool errors and exit codes without a real Docker run.

The script derives the repository from its own location, so each test copies it into a temporary
tree with fixture Swift files. A stub `docker` in front of PATH records its calls and answers
`info` and `run` as the test requires.
"""

import os
import re
import shutil
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/check_shared_swift.sh"
SHARED = "apps/mobile/ios/Shared"
TESTS = "apps/mobile/ios/RunnerTests"
FOUNDATION_ONLY = "import Foundation\n\nstruct Value {}\n"
TEST_ONLY = "import XCTest\n@testable import Runner\n\nfinal class T: XCTestCase {}\n"


def listed(array: str) -> tuple[str, ...]:
    """File names of an array in the script, so a new Swift file needs one list only."""
    block = re.search(rf"^readonly -a {array}=\(\n(.*?)^\)", SCRIPT.read_text(), re.MULTILINE | re.DOTALL)
    names = re.findall(r'^\s+"\$\w+/([^"/]+\.swift)"$', block[1], re.MULTILINE) if block else []
    if not names:
        raise AssertionError(f"{array} missing or empty in {SCRIPT}")
    return tuple(names)


LISTED_SOURCES = listed("SOURCES")
LISTED_TESTS = listed("TESTS")
SUMMARY = (
    "Test Suite 'All tests' passed at 2026-12-14 08:00:00.000\n"
    "\t Executed 66 tests, with 0 failures (0 unexpected) in 0.016 (0.016) seconds\n"
)
# Tools the script needs besides docker; used to build a PATH without docker.
TOOLS = ("bash", "sed", "grep", "mktemp", "dirname", "cat", "cp", "mkdir", "rm", "tail", "awk")

STUB = """#!/usr/bin/env bash
echo "$*" >> "$STUB_LOG"
case "$1" in
  info) exit "${STUB_INFO_STATUS:-0}" ;;
  run) printf '%s' "${STUB_RUN_OUTPUT:-}"; exit "${STUB_RUN_STATUS:-0}" ;;
  *) exit 99 ;;
esac
"""


def make_executable(path: Path, content: str) -> None:
    path.write_text(content)
    path.chmod(path.stat().st_mode | stat.S_IXUSR)


class CheckSharedSwiftTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        base = Path(directory.name)
        self.repo = base / "repo"
        (self.repo / "scripts").mkdir(parents=True)
        shutil.copy(SCRIPT, self.repo / "scripts/check_shared_swift.sh")
        (self.repo / SHARED).mkdir(parents=True)
        (self.repo / TESTS).mkdir(parents=True)
        for name in LISTED_SOURCES:
            (self.repo / SHARED / name).write_text(FOUNDATION_ONLY)
        for name in LISTED_TESTS:
            (self.repo / TESTS / name).write_text(TEST_ONLY)
        (self.repo / SHARED / "GainerHealthTypes.swift").write_text("import HealthKit\n")
        (self.repo / TESTS / "WatchTests.swift").write_text(
            "import HealthKit\nimport XCTest\n@testable import Runner\n"
        )
        self.bin = base / "bin"
        self.bin.mkdir()
        make_executable(self.bin / "docker", STUB)
        self.stub_log = base / "docker.log"
        self.tmp = base / "tmp"
        self.tmp.mkdir()

    def run_script(self, path=None, **stub):
        env = {
            "PATH": path or f"{self.bin}{os.pathsep}{os.environ['PATH']}",
            "STUB_LOG": str(self.stub_log),
            "TMPDIR": str(self.tmp),
            **stub,
        }
        return subprocess.run(
            ["bash", str(self.repo / "scripts/check_shared_swift.sh")],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )

    def docker_calls(self):
        return self.stub_log.read_text().splitlines() if self.stub_log.exists() else []

    def test_green_run_prints_summary_and_leaves_no_temp_dir(self):
        result = self.run_script(STUB_RUN_OUTPUT=SUMMARY)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Executed 66 tests, with 0 failures", result.stdout)
        run_calls = [call for call in self.docker_calls() if call.startswith("run ")]
        self.assertEqual(len(run_calls), 1)
        self.assertIn("--rm", run_calls[0])
        self.assertIn(":/pkg:ro", run_calls[0])
        self.assertEqual(list(self.tmp.iterdir()), [])

    def test_compile_error_exits_1_with_repo_paths(self):
        output = "/w/Sources/Runner/GainerWatchScreen.swift:431:28: error: cannot convert value\n"

        result = self.run_script(STUB_RUN_OUTPUT=output, STUB_RUN_STATUS="1")

        self.assertEqual(result.returncode, 1)
        self.assertIn(f"{SHARED}/GainerWatchScreen.swift:431:28: error: cannot convert value", result.stdout)
        self.assertEqual(list(self.tmp.iterdir()), [])

    def test_docker_error_exits_2(self):
        for status in ("125", "137"):
            with self.subTest(status=status):
                result = self.run_script(STUB_RUN_OUTPUT="pull access denied\n", STUB_RUN_STATUS=status)

                self.assertEqual(result.returncode, 2)
                self.assertIn("pull access denied", result.stderr)

    def test_unreachable_daemon_exits_2_without_run(self):
        result = self.run_script(STUB_INFO_STATUS="1")

        self.assertEqual(result.returncode, 2)
        self.assertIn("Docker-Daemon nicht erreichbar", result.stderr)
        self.assertEqual(self.docker_calls(), ["info"])

    def test_missing_docker_exits_2(self):
        tools = self.tmp.parent / "tools"
        tools.mkdir()
        for tool in TOOLS:
            located = shutil.which(tool)
            if located is None:
                self.skipTest(f"{tool} fehlt")
            (tools / tool).symlink_to(located)

        result = self.run_script(path=str(tools))

        self.assertEqual(result.returncode, 2)
        self.assertIn("docker fehlt im PATH", result.stderr)

    def test_unlisted_foundation_only_files_exit_2_before_docker(self):
        (self.repo / SHARED / "Tmp.swift").write_text(FOUNDATION_ONLY)
        (self.repo / TESTS / "TmpTests.swift").write_text(TEST_ONLY)
        (self.repo / SHARED / "Connectivity.swift").write_text("@preconcurrency import WatchConnectivity\n")

        result = self.run_script()

        self.assertEqual(result.returncode, 2)
        self.assertIn(f"{SHARED}/Tmp.swift importiert nur Foundation: in SOURCES aufnehmen", result.stderr)
        self.assertIn(f"{TESTS}/TmpTests.swift importiert nur XCTest Runner: in TESTS aufnehmen", result.stderr)
        self.assertNotIn("Connectivity.swift", result.stderr)
        self.assertEqual(self.docker_calls(), [])

    def test_foreign_import_in_listed_file_exits_2_before_docker(self):
        (self.repo / SHARED / "GainerWatchContracts.swift").write_text(
            "import Foundation\ninternal import struct HealthKit.HKUnit // Kommentar\n"
        )
        (self.repo / TESTS / "WatchScreenTests.swift").write_text("import XCTest\n@_spi(Test) @testable import UIKit\n")

        result = self.run_script()

        self.assertEqual(result.returncode, 2)
        self.assertIn("GainerWatchContracts.swift importiert HealthKit; in SOURCES", result.stderr)
        self.assertIn("WatchScreenTests.swift importiert UIKit; in TESTS", result.stderr)
        self.assertEqual(self.docker_calls(), [])

    def test_missing_listed_file_exits_2_before_docker(self):
        (self.repo / TESTS / "WatchSetDraftTests.swift").unlink()

        result = self.run_script()

        self.assertEqual(result.returncode, 2)
        self.assertIn(f"{TESTS}/WatchSetDraftTests.swift fehlt (steht in TESTS)", result.stderr)
        self.assertEqual(self.docker_calls(), [])

    def test_missing_or_empty_list_fails(self):
        script = self.repo / "scripts/check_shared_swift.sh"
        for content in ("", "readonly -a SOURCES=()\n", "readonly -a SOURCES=(\n)\n"):
            with self.subTest(content=content), mock.patch(f"{__name__}.SCRIPT", script):
                script.write_text(content)

                with self.assertRaisesRegex(AssertionError, "^SOURCES missing or empty in .*check_shared_swift.sh$"):
                    listed("SOURCES")


if __name__ == "__main__":
    unittest.main()
