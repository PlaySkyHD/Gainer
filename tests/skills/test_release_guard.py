"""Release guard: one test per rejection from AC 2/3, a success case and publishing, offline."""

import contextlib
import io
import os
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import release_guard  # noqa: E402

REPO = "PlaySkyHD/Gainer"
SHA = "b" * 40
VERSION = "v0.3.0"
MARKER = f"<!-- gainer-release-notes: {VERSION} sha={SHA} -->"
NOTES = MARKER + "\n\n## Neu und verbessert\n\n- Etwas Neues.\n"


def draft(tag=VERSION, body=NOTES, is_draft=True, release_id=7):
    return {"id": release_id, "tag_name": tag, "draft": is_draft, "body": body}


class FakeApi:
    def __init__(self, tags=("v0.2.0",), releases=None, fail=None, tag_status=None):
        self.tags = list(tags)
        self.releases = [draft()] if releases is None else releases
        self.fail = fail
        self.tag_status = tag_status
        self.calls = []
        self.tag_shas = {}

    def __call__(self, method, endpoint, payload=None):
        self.calls.append((method, endpoint, payload))
        if self.fail and self.fail in endpoint:
            raise OSError(f"GitHub API {method} {endpoint} failed: HTTP 502")
        if "/git/matching-refs/tags/" in endpoint:
            prefix = endpoint.rsplit("/", 1)[1]
            return [
                {"ref": f"refs/tags/{tag}", "object": {"sha": self.tag_shas.get(tag, "c" * 40), "type": "commit"}}
                for tag in self.tags
                if tag.startswith(prefix)
            ]
        if "/releases?" in endpoint:
            page = int(endpoint.rsplit("page=", 1)[1])
            return self.releases[(page - 1) * 100 : page * 100]
        if method == "POST" and endpoint.endswith("/git/refs"):
            if self.tag_status:
                raise OSError(
                    f"GitHub API POST {endpoint} failed: gh: Resource not accessible (HTTP {self.tag_status})"
                )
            tag = payload["ref"].removeprefix("refs/tags/")
            self.tags.append(tag)
            self.tag_shas[tag] = payload["sha"]
            return {}
        if method == "PATCH":
            self.releases[0]["draft"] = payload["draft"]
            return {}
        if "/git/ref/tags/" in endpoint:
            return {"object": {"sha": SHA, "type": "commit"}}
        if "/releases/" in endpoint:
            return dict(self.releases[0], html_url="https://example.invalid/release")
        raise AssertionError(f"unexpected call {method} {endpoint}")


def run_guard(api, *extra, version=VERSION, sha=SHA):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = release_guard.main(["--repo", REPO, "--version", version, "--sha", sha, *extra], request=api)
    return code, out.getvalue()


class ValidateTests(unittest.TestCase):
    def assert_rejected(self, api, fragment, **kwargs):
        code, out = run_guard(api, **kwargs)
        self.assertEqual(1, code, out)
        self.assertIn("::error::", out)
        self.assertIn(fragment, out)
        self.assertFalse([c for c in api.calls if c[0] != "GET"], "validate must not write")

    def test_valid_draft_passes_and_writes_outputs(self):
        with tempfile.TemporaryDirectory() as temp:
            output = Path(temp) / "out"
            os.environ["GITHUB_OUTPUT"] = str(output)
            self.addCleanup(os.environ.pop, "GITHUB_OUTPUT", None)
            code, out = run_guard(FakeApi())
            self.assertEqual(0, code, out)
            app_notes = '{"version":"0.3.0","sections":[{"title":"Neu und verbessert","items":["Etwas Neues."]}]}'
            self.assertEqual(
                f"marketing_version=0.3.0\nrelease_id=7\napp_notes={app_notes}\nhas_app_notes=true\n",
                output.read_text(),
            )

    def test_internal_only_notes_have_no_app_notes(self):
        with tempfile.TemporaryDirectory() as temp:
            output = Path(temp) / "out"
            os.environ["GITHUB_OUTPUT"] = str(output)
            self.addCleanup(os.environ.pop, "GITHUB_OUTPUT", None)
            code, out = run_guard(FakeApi(releases=[draft(body=MARKER + "\n\n## Intern\n\n- Nur intern.\n")]))
            self.assertEqual(0, code, out)
            lines = output.read_text().splitlines()
            self.assertIn('app_notes={"version":"0.3.0","sections":[]}', lines)
            self.assertIn("has_app_notes=false", lines)

    def test_ai_assistants_only_notes_have_app_notes(self):
        with tempfile.TemporaryDirectory() as temp:
            output = Path(temp) / "out"
            os.environ["GITHUB_OUTPUT"] = str(output)
            self.addCleanup(os.environ.pop, "GITHUB_OUTPUT", None)
            body = MARKER + "\n\n## KI-Assistenten\n\n- Connector aktualisieren.\n\n## Intern\n\n- Weg.\n"
            code, out = run_guard(FakeApi(releases=[draft(body=body)]))
            self.assertEqual(0, code, out)
            lines = output.read_text().splitlines()
            self.assertIn(
                'app_notes={"version":"0.3.0","sections":[{"title":"KI-Assistenten",'
                '"items":["Connector aktualisieren."]}]}',
                lines,
            )
            self.assertIn("has_app_notes=true", lines)

    def test_missing_draft(self):
        self.assert_rejected(FakeApi(releases=[]), "skill 'release'")

    def test_empty_body(self):
        self.assert_rejected(FakeApi(releases=[draft(body="  \n")]), "skill 'release'")

    def test_missing_marker(self):
        self.assert_rejected(FakeApi(releases=[draft(body="## Neu\n- Etwas.\n")]), "marker")

    def test_marker_for_other_version(self):
        body = NOTES.replace(VERSION, "v0.2.9", 1)
        self.assert_rejected(FakeApi(releases=[draft(body=body)]), "marker")

    def test_marker_for_other_sha(self):
        body = NOTES.replace(SHA, "a" * 40, 1)
        self.assert_rejected(FakeApi(releases=[draft(body=body)]), "marker")

    def test_marker_only(self):
        self.assert_rejected(FakeApi(releases=[draft(body=MARKER + "\n\n")]), "only the marker")

    def test_published_release_is_not_a_draft(self):
        self.assert_rejected(FakeApi(releases=[draft(is_draft=False)]), "exactly one draft")

    def test_two_drafts_for_the_version(self):
        self.assert_rejected(FakeApi(releases=[draft(), draft(release_id=8)]), "exactly one draft")

    def test_draft_found_on_second_page(self):
        others = [draft(tag=f"v0.0.{n}", release_id=100 + n) for n in range(100)]
        code, out = run_guard(FakeApi(releases=others + [draft()]))
        self.assertEqual(0, code, out)

    def test_invalid_version(self):
        self.assert_rejected(FakeApi(), "vMAJOR.MINOR.PATCH", version="0.3.0")

    def test_version_with_leading_zero(self):
        self.assert_rejected(FakeApi(), "vMAJOR.MINOR.PATCH", version="v0.03.0")

    def test_invalid_sha(self):
        self.assert_rejected(FakeApi(), "40-character", sha="abc123")

    def test_existing_tag(self):
        self.assert_rejected(FakeApi(tags=["v0.2.0", VERSION]), "already exists")

    def test_version_not_greater_than_highest_tag(self):
        self.assert_rejected(FakeApi(tags=["v0.10.0", "v0.9.0"]), "greater than v0.10.0")

    def test_without_tags_version_must_exceed_pubspec_base(self):
        self.assert_rejected(FakeApi(tags=[]), "greater than v0.1.0", version="v0.1.0")

    def test_without_tags_higher_version_passes(self):
        code, out = run_guard(
            FakeApi(tags=[], releases=[draft(tag="v0.1.1", body=NOTES.replace(VERSION, "v0.1.1"))]), version="v0.1.1"
        )
        self.assertEqual(0, code, out)

    def test_api_failure_fails_closed(self):
        self.assert_rejected(FakeApi(fail="/releases?"), "HTTP 502")


class PublishTests(unittest.TestCase):
    def test_creates_tag_then_publishes_and_reads_back(self):
        api = FakeApi()
        code, out = run_guard(api, "--publish", "--release-id", "7")
        self.assertEqual(0, code, out)
        writes = [(m, e) for m, e, _ in api.calls if m != "GET"]
        self.assertEqual([("POST", f"repos/{REPO}/git/refs"), ("PATCH", f"repos/{REPO}/releases/7")], writes)
        self.assertIn(("POST", f"repos/{REPO}/git/refs", {"ref": f"refs/tags/{VERSION}", "sha": SHA}), api.calls)

    def test_rerun_after_tag_creation_skips_existing_tag(self):
        api = FakeApi(tags=["v0.2.0", VERSION])
        api.tag_shas[VERSION] = SHA
        code, out = run_guard(api, "--publish", "--release-id", "7")
        self.assertEqual(0, code, out)
        self.assertEqual([("PATCH", f"repos/{REPO}/releases/7")], [(m, e) for m, e, _ in api.calls if m != "GET"])

    def test_existing_tag_on_other_sha_fails(self):
        api = FakeApi(tags=["v0.2.0", VERSION])
        code, out = run_guard(api, "--publish", "--release-id", "7")
        self.assertEqual(1, code)
        self.assertIn("points to", out)
        self.assertEqual([], [c for c in api.calls if c[0] != "GET"])

    def test_tag_refused_for_workflow_changes_names_cause_and_way(self):
        for status in (403, 404):
            with self.subTest(status=status):
                api = FakeApi(tag_status=status)
                code, out = run_guard(api, "--publish", "--release-id", "7")
                self.assertEqual(1, code)
                self.assertIn(release_guard.TAG_REFUSED_HINT, out)
                self.assertIn(".github/workflows/", out)
                self.assertIn(f"HTTP {status}", out)
                self.assertEqual(["POST"], [m for m, _, _ in api.calls if m != "GET"])

    def test_other_tag_error_keeps_generic_message(self):
        api = FakeApi(tag_status=502)
        code, out = run_guard(api, "--publish", "--release-id", "7")
        self.assertEqual(1, code)
        self.assertIn("HTTP 502", out)
        self.assertNotIn(".github/workflows/", out)

    def test_fails_when_release_stays_draft(self):
        api = FakeApi()
        api.releases[0]["tag_name"] = "v9.9.9"
        code, out = run_guard(api, "--publish", "--release-id", "7")
        self.assertEqual(1, code)
        self.assertIn("still a draft", out)

    def test_rejects_non_numeric_release_id(self):
        api = FakeApi()
        code, _ = run_guard(api, "--publish", "--release-id", "7;x")
        self.assertEqual(1, code)
        self.assertEqual([], api.calls)


if __name__ == "__main__":
    unittest.main()
