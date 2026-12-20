"""Findings of scripts/check_sonar_python.py for Sonar python:S5778, S3358 (#1055), S5899, S7494 (#1078, #1081), S3516 (#1131).

The regression cases are the Sonar findings at 899479a (#521), 6c1832f6 (PR #1054), 61d60758 (PR #1052),
b8ab8fc9 (PR #1056, S5899), 5ee694d1 (PR #1076, S7494) and 93735dc0 (PR #1130, S3516).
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

UNITTEST_CLASS = "import unittest\n\n\nclass T(unittest.TestCase):\n"
HEADER = "import io\nimport unittest\n\n\nclass T(unittest.TestCase):\n    def test_x(self):\n"


def test_class(body):
    """A unittest.TestCase class T with the given members (lines without indentation)."""
    return UNITTEST_CLASS + textwrap.indent(textwrap.dedent(body), " " * 4)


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

    def test_helper_unused_in_its_class_is_a_finding(self):
        source = test_class("def copy_wrapper(self):\n    pass\n")
        source += "\n\nclass Sub(T):\n    def extra(self):\n        pass\n\n    def test_x(self):\n"
        source += "        self.copy_wrapper()\n"
        code, out, _ = self.run_check(source)
        self.assertEqual(code, 1)
        expected = r":5: T\.copy_wrapper is no test and unused in its class \(python:S5899\)\n"
        expected += r".*:10: Sub\.extra is no test and unused in its class \(python:S5899\)\n$"
        self.assertRegex(out, expected)
        imported = "from unittest import IsolatedAsyncioTestCase\n\n\nclass T(IsolatedAsyncioTestCase):\n"
        imported += "    async def helper(self):\n        pass\n"
        self.assertIn(":5: T.helper is no test", self.run_check(imported)[1])
        # A plain class of the same name elsewhere does not hide the TestCase class.
        shadowed = test_class("def helper(self):\n    pass\n") + "\n\ndef factory():\n    class T:\n        pass\n"
        self.assertIn(":5: T.helper is no test", self.run_check(shadowed)[1])
        # A pytest fixture parameter counts like self (Sonar isHelper).
        fixture = "import pytest\n" + test_class(
            "@pytest.fixture\ndef repo(self):\n    pass\n\ndef helper(self, repo):\n"
        )
        self.assertIn(":10: T.helper is no test", self.run_check(fixture + "        pass\n")[1])

    def test_exempt_or_used_methods_are_no_finding(self):
        cases = {
            "test and unittest methods": "def setUp(self):\n    pass\n\ndef test_x(self):\n    pass\n",
            "private name": "def _helper(self):\n    pass\n",
            "parameter": "def helper(self, value):\n    pass\n",
            "decorator": "@property\ndef helper(self):\n    pass\n",
            "called in the class": "def helper(self):\n    pass\n\ndef test_x(self):\n    self.helper()\n",
            "passed as reference": "def helper(self):\n    pass\n\ndef test_x(self):\n    run(self.helper)\n",
        }
        for name, body in cases.items():
            with self.subTest(name):
                self.assert_clean(test_class(body))
        mixin = "import unittest\n\n\nclass T(Mixin, unittest.TestCase):\n    def helper(self):\n        pass\n"
        self.assert_clean(mixin)
        self.assert_clean("class T(Base):\n    def helper(self):\n        pass\n")

    def test_dict_of_transformed_generator_is_a_finding(self):
        source = "x = dict(b for n in nodes for b in bindings(n))\ny = dict(line.split('=', 1) for line in lines)\n"
        code, out, _ = self.run_check(source)
        self.assertEqual(code, 1)
        self.assertRegex(out, r":1: dict constructor with generator.*\(python:S7494\)\n.*:2: .*S7494")
        # Only module functions count; a method of the same name does not.
        method = "def pair(x) -> list:\n    pass\n\n\nclass C:\n    def pair(self) -> tuple:\n        pass\n\n\n"
        self.assertEqual(self.run_check(method + "dict(pair(x) for x in xs)\n")[0], 1)

    def test_dict_of_tuples_and_other_constructors_are_no_finding(self):
        cases = {
            "tuple literal": "dict((k, v) for k, v in xs)\n",
            "tuple call": "dict(tuple(p) for p in xs)\n",
            "annotated tuple function": "def pair(x) -> tuple[str, str]:\n    pass\n\n\ndict(pair(x) for x in xs)\n",
            "imported dict": "from x import dict\n\ndict(f(x) for x in xs)\n",
            "list and set (Ruff C400/C401)": "list(f(x) for x in xs)\nset(f(x) for x in xs)\n",
        }
        for name, source in cases.items():
            with self.subTest(name):
                self.assert_clean(source)

    def test_same_literal_on_every_return_is_a_finding(self):
        # missing() in scripts/apple_doc.py at 93735dc0 (PR #1130).
        missing = (
            "def missing(path, fetch):\n    print(path)\n    try:\n        found = fetch(path)\n"
            "    except OSError:\n        return 2\n    if found:\n        print(found)\n    return 2\n"
        )
        negative = "\n\nasync def g(x):\n    if x:\n        return -1\n    return -1\n"
        code, out, _ = self.run_check(missing + negative)
        self.assertEqual(code, 1)
        self.assertRegex(out, r":1: function always returns the same value \(python:S3516\)\n.*:12: .*S3516\)\n$")

    def test_different_or_empty_returns_are_no_finding(self):
        cases = {
            "different values": "def f(x):\n    if x:\n        return 1\n    return 2\n",
            "return without value": "def f(x):\n    if x:\n        return\n    return 2\n",
            "return None": "def f(x):\n    if x:\n        return None\n    return None\n",
            "raise in body": "def f(x):\n    if x:\n        raise ValueError\n    if x > 1:\n        return 2\n    return 2\n",
            "nested function": "def f(x):\n    def g():\n        return 2\n\n    return 2\n",
            "other spelling": "def f(x):\n    if x:\n        return 0x10\n    return 0o20\n",
            "ellipsis": "def f(x):\n    if x:\n        return ...\n    return ...\n",
        }
        for name, source in cases.items():
            with self.subTest(name):
                self.assert_clean(source)

    def test_coding_declaration_is_honoured(self):
        source = b"# coding: latin-1\n" + "s = 'é'\n".encode("latin-1") + b"x = 1 if a else 2 if b else 3\n"
        code, out, _ = self.run_check(source)
        self.assertEqual(code, 1)
        self.assertIn(":3: nested conditional expression (python:S3358)", out)

    def test_declaration_the_decoder_rejects_keeps_other_rules(self):
        # The interpreter accepts a non-ASCII byte after the coding cookie; importlib's decoder does not.
        source = b"# coding: latin-1 # \xe9\n" + b"x = 1 if a else 2 if b else 3\n"
        code, out, _ = self.run_check(source)
        self.assertEqual((code, out.count("python:S3358")), (1, 1))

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
