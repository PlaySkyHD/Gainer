"""Findings of scripts/check_sonar_python.py for Sonar python:S5778 and python:S3358 (issue #1055).

The regression cases are the Sonar findings at 899479a (#521), 6c1832f6 (PR #1054) and 61d60758 (PR #1052).
"""

import contextlib
import io
import os
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/check_sonar_python.py"
check = load_script("check_sonar_python", SCRIPT)

HEADER = "import io\nimport unittest\n\n\nclass T(unittest.TestCase):\n    def test_x(self):\n"


def test_case(body):
    """A TestCase method with the given body (lines without indentation)."""
    return HEADER + textwrap.indent(textwrap.dedent(body), " " * 8)


class CheckSonarPythonTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(dir=os.getcwd())
        self.addCleanup(self._tmp.cleanup)
        self.count = 0

    def run_check(self, source):
        self.count += 1
        path = Path(self._tmp.name, f"case{self.count}.py")
        path.write_bytes(source if isinstance(source, bytes) else source.encode("utf-8"))
        stdout, stderr = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
            code = check.main([str(path)])
        return code, stdout.getvalue(), stderr.getvalue()

    def assert_clean(self, source):
        code, out, _ = self.run_check(source)
        self.assertEqual((code, out), (0, ""))

    def test_fixture_call_in_block_is_a_finding(self):
        code, out, _ = self.run_check(
            test_case('with self.assertRaisesRegex(ValueError, "x"):\n    run(snapshot("a"))\n')
        )
        self.assertEqual(code, 1)
        self.assertRegex(out, r"case1\.py:7: 2 calls in assertRaises block \(python:S5778\)\n$")

    def test_safe_calls_are_not_counted(self):
        cases = {
            "prebuilt fixture and builtin": 'state = snapshot("a")\nwith self.assertRaises(ValueError):\n    run(state, str(1))\n',
            "imported call as argument": "with self.assertRaises(ValueError):\n    run(io.StringIO())\n",
            "calls in a nested lambda": "with self.assertRaises(ValueError):\n    run(lambda: snapshot(make()))\n",
            "empty set and chain receiver": "with self.assertRaises(ValueError):\n    Foo().run(set())\n",
            "callable resolver": 'with self.assertRaises(ValueError):\n    getattr(obj, "run")(1)\n',
        }
        for name, body in cases.items():
            with self.subTest(name):
                self.assert_clean(test_case(body))

    def test_counted_calls_stay_counted(self):
        cases = {
            "set with arguments": "with self.assertRaises(ValueError):\n    run(set([1]))\n",
            "unpacked imported call": "with self.assertRaises(ValueError):\n    run(*io.StringIO())\n",
            "constructor with arguments": "with self.assertRaises(ValueError):\n    Foo(1).run()\n",
            # Sonar excludes a resolver only as callee; its applied result as an argument counts.
            # Sonar exempts an imported call only as argument of a call, not as class keyword.
            "imported call as class keyword": (
                "with self.assertRaises(ValueError):\n    class X(metaclass=io.StringIO()):\n        pass\n    run()\n"
            ),
            "applied resolver as argument": 'with self.assertRaises(ValueError):\n    f(getattr(obj, "x")(1))\n',
        }
        for name, body in cases.items():
            with self.subTest(name):
                code, out, _ = self.run_check(test_case(body))
                self.assertEqual(code, 1, out)

    def test_direct_call_with_lambda_is_a_finding(self):
        code, out, _ = self.run_check(test_case("self.assertRaises(ValueError, lambda: f(g()))\n"))
        self.assertEqual(code, 1)
        self.assertIn(":7: 2 calls in assertRaises block (python:S5778)", out)
        self.assert_clean(test_case("self.assertRaises(ValueError, f, 1)\n"))

    def test_pytest_raises_and_base_classes(self):
        pytest_source = "from pytest import raises\n\n\ndef test_x():\n    with raises(ValueError):\n        f(g())\n"
        self.assertEqual(self.run_check(pytest_source)[0], 1)
        derived = "import unittest\n\n\nclass Base(unittest.TestCase):\n    pass\n\n\nclass T(Base):\n"
        derived += "    def test_x(self):\n        with self.assertRaises(ValueError):\n            f(g())\n"
        self.assertEqual(self.run_check(derived)[0], 1)
        aliased = "from unittest import TestCase as Base\n\n\nclass T(Base):\n"
        aliased += "    def test_x(self):\n        with self.assertRaises(ValueError):\n            f(g())\n"
        self.assertEqual(self.run_check(aliased)[0], 1)
        plain = "class T:\n    def test_x(self):\n        with self.assertRaises(ValueError):\n            f(g())\n"
        self.assert_clean(plain)

    def test_nested_conditional_outside_comprehension_is_a_finding(self):
        source = 'z = x + (a if c else "") if d else y\nw = [x + (a if c else "") if d else y for x in v]\n'
        code, out, _ = self.run_check(source)
        self.assertEqual(code, 1)
        self.assertRegex(out, r"^\S+:1: nested conditional expression \(python:S3358\)\n$")

    def test_coding_declaration_is_honoured(self):
        source = b"# coding: latin-1\n" + "s = 'é'\n".encode("latin-1") + b"x = 1 if a else 2 if b else 3\n"
        code, out, _ = self.run_check(source)
        self.assertEqual(code, 1)
        self.assertIn(":3: nested conditional expression (python:S3358)", out)

    def test_unparsable_and_missing_files_are_skipped(self):
        self.assert_clean("def broken(:\n")
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            code = check.main([str(Path(self._tmp.name, "missing.py"))])
        self.assertEqual((code, stdout.getvalue()), (0, ""))

    def test_path_outside_allowed_directories_exits_2(self):
        stderr = io.StringIO()
        with contextlib.redirect_stderr(stderr):
            code = check.main(["/"])
        self.assertEqual(code, 2)
        self.assertIn("outside the working and temp directories", stderr.getvalue())

    def test_cli_exit_codes(self):
        clean = Path(self._tmp.name, "clean.py")
        clean.write_text("x = 1\n", encoding="utf-8")
        result = subprocess.run([sys.executable, str(SCRIPT), str(clean)], capture_output=True, text=True, check=False)
        self.assertEqual((result.returncode, result.stdout), (0, ""))


if __name__ == "__main__":
    unittest.main()
