"""scripts/apple_doc.py (#1126): Apple documentation JSON as text, offline against saved responses."""

import contextlib
import io
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FIXTURES = Path(__file__).resolve().parent / "fixtures" / "apple_doc"
sys.path.insert(0, str(ROOT / "scripts"))
import apple_doc  # noqa: E402

WK_PATH = "bundleresources/information-property-list/wkbackgroundmodes"
HTML = b"<!DOCTYPE html><html><body>Not Found</body></html>"


def url(path):
    return f"{apple_doc.BASE}{path}.json"


def fixture(name):
    return 200, (FIXTURES / name).read_bytes()


class FakeServer:
    def __init__(self, responses):
        self.responses = responses
        self.calls = []
        self.sleeps = []

    def fetch(self, requested):
        self.calls.append(requested)
        answer = self.responses.get(requested, (404, HTML))
        return answer.pop(0) if isinstance(answer, list) else answer

    def run(self, *argv):
        stdout, stderr = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
            code = apple_doc.main(list(argv), fetch=self.fetch, sleep=self.sleeps.append)
        return code, stdout.getvalue(), stderr.getvalue()


class AppleDocTest(unittest.TestCase):
    def test_prints_platform_and_possible_values(self):
        server = FakeServer({url(WK_PATH): fixture("wkbackgroundmodes.json")})

        code, out, _ = server.run(WK_PATH)

        self.assertEqual(code, 0)
        self.assertEqual(server.calls, [url(WK_PATH)])
        lines = out.splitlines()
        self.assertEqual(lines[:2], ["WKBackgroundModes (Property List Key)", "Plattformen: watchOS 3.0+"])
        self.assertIn("- workout-processing: Allows an active workout session to run in the background.", lines)
        self.assertIn("enable both an extended runtime session mode and the workout-processing mode.", out)

    def test_reads_nested_text_as_string_and_list(self):
        path = "example/examplerequest"
        server = FakeServer({url(path): fixture("nested.json")})

        code, out, _ = server.run(f"https://developer.apple.com/documentation/{path}")

        self.assertEqual(code, 0)
        self.assertEqual(
            out.splitlines(),
            [
                "ExampleRequest (Object)",
                "Plattformen: iOS 17.0+ (veraltet ab 18.0) (Beta)",
                "A request body.",
                "Deklaration: object ExampleRequest",
                "## Properties",
                "- mode (required) [allowedValues=FAST, SLOW]: The mode, see Mode.",
                "- note: nil omits it.",
                "## Discussion",
                "Send it once. Retry on error.",
                "- First item.",
                "{",
                '  "mode": "FAST"',
                "}",
                "Note: Unknown",
            ],
        )

    def test_grep_keeps_title_and_matching_sentences(self):
        server = FakeServer({url(WK_PATH): fixture("wkbackgroundmodes.json")})

        code, out, _ = server.run(WK_PATH, "--grep", "WORKOUT")

        self.assertEqual(code, 0)
        lines = out.splitlines()
        self.assertEqual(lines[0], "WKBackgroundModes (Property List Key)")
        self.assertEqual(len(lines), 3)
        self.assertTrue(lines[1].startswith("- workout-processing: "))
        self.assertTrue(lines[2].startswith("However, you can enable both"))

    def test_missing_suffix_lists_matching_parent_references(self):
        parent = "watchconnectivity/wcsession"
        server = FakeServer({url(parent): fixture("wcsession.json")})

        code, out, err = server.run(f"{parent}/transferFile")

        self.assertEqual(code, 2)
        self.assertEqual(server.calls, [url(f"{parent}/transferFile"), url(parent)])
        self.assertEqual(out, "watchconnectivity/wcsession/transferfile(_:metadata:)\n")
        self.assertIn("Passende Pfade der Elternseite", err)

    def test_html_answer_without_parent_match_ends_with_exit_2(self):
        server = FakeServer({url("healthkit/unknownthing"): (200, HTML)})

        code, out, err = server.run("healthkit/unknownthing")

        self.assertEqual(code, 2)
        self.assertEqual(out, "")
        self.assertIn("Keine passende Referenz", err)

    def test_retries_transient_errors_then_reads(self):
        server = FakeServer({url(WK_PATH): [(503, b""), (None, b""), fixture("wkbackgroundmodes.json")]})

        code, out, _ = server.run(WK_PATH)

        self.assertEqual(code, 0)
        self.assertEqual(server.sleeps, [2, 4])
        self.assertIn("workout-processing", out)

    def test_gives_up_after_bounded_retries(self):
        server = FakeServer({url(WK_PATH): (None, b"")})

        code, out, err = server.run(WK_PATH)

        self.assertEqual(code, 1)
        self.assertEqual(len(server.calls), apple_doc.RETRIES + 1)
        self.assertEqual(out, "")
        self.assertIn("Netzfehler", err)

    def test_client_error_is_not_retried(self):
        server = FakeServer({url(WK_PATH): (403, HTML)})

        code, _, err = server.run(WK_PATH)

        self.assertEqual(code, 1)
        self.assertEqual(server.calls, [url(WK_PATH)])
        self.assertIn("HTTP 403", err)

    def test_invalid_grep_is_an_argument_error_not_exit_2(self):
        server = FakeServer({})

        code, _, err = server.run(WK_PATH, "--grep", "(")

        self.assertEqual(code, 1)
        self.assertEqual(server.calls, [])
        self.assertIn("--grep", err)


if __name__ == "__main__":
    unittest.main()
