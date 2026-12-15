"""TestFlight refresh script against a faked App Store Connect API (#635), offline."""

import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
import urllib.parse
from datetime import UTC, datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import testflight_refresh as refresh  # noqa: E402

NOW = datetime(2026, 12, 7, 5, 23, tzinfo=UTC).timestamp()
DAY = 86400
TAGS = "a" * 40 + "\trefs/tags/v0.3.0\n" + "b" * 40 + "\trefs/tags/v0.10.1\n" + "c" * 40 + "\trefs/tags/vnext\n"


def fake_sign(_key, _message):
    return b"\x01" * 64


def iso(timestamp):
    return datetime.fromtimestamp(timestamp, UTC).strftime("%Y-%m-%dT%H:%M:%S.000+00:00")


class FakeAsc:
    def __init__(
        self,
        age_days=70,
        numbers=("3.1", "812.1"),
        groups=None,
        submit_status=201,
        existing_submission=False,
        pages=1,
        submit_code="ENTITY_UNPROCESSABLE.INVALID_QC_STATE",
    ):
        self.age_days = age_days
        self.numbers = list(numbers)
        self.groups = groups if groups is not None else {"Extern": False}
        self.submit_status = submit_status
        self.existing_submission = existing_submission
        self.submit_code = submit_code
        self.pages = pages
        self.localizations = {}
        self.calls = []

    def __call__(self, method, url, headers, body):
        parsed = urllib.parse.urlsplit(url)
        params = dict(urllib.parse.parse_qsl(parsed.query))
        payload = json.loads(body) if body else None
        self.calls.append((method, parsed.path, params, payload))
        return self.route(method, parsed.path, params, payload)

    def route(self, method, path, params, payload):
        if path == "/v1/builds":
            return self.builds(params)
        if path == "/v1/betaAppReviewSubmissions" and method == "POST":
            return self.submit()
        return self.other(method, path, params, payload)

    def builds(self, params):
        if params.get("sort") == "-uploadedDate":
            builds = (
                []
                if self.age_days is None
                else [
                    {"id": "old", "attributes": {"uploadedDate": iso(NOW - self.age_days * DAY - 60), "version": "5"}}
                ]
            )
            return 200, self.json(builds)
        if "filter[version]" in params:
            return 200, self.json([{"id": "new", "attributes": {"processingState": "VALID"}}])
        return self.number_page(params)

    def submit(self):
        if self.submit_status == 409:
            return 409, json.dumps({"errors": [{"code": "ENTITY_ERROR", "detail": "conflict"}]}).encode()
        if self.submit_status == 422:
            return 422, json.dumps({"errors": [{"code": self.submit_code, "detail": "invalid state"}]}).encode()
        return 201, self.json({"id": "sub1"})

    def other(self, method, path, params, payload):
        if path == "/v1/apps":
            return 200, self.json(
                [{"id": "app1", "attributes": {"bundleId": params["filter[bundleId]"], "primaryLocale": "de-DE"}}]
            )
        if path == "/v1/betaGroups":
            return 200, self.json(
                [
                    {"id": f"group-{name}", "attributes": {"name": name, "isInternalGroup": internal}}
                    for name, internal in self.groups.items()
                    if name.startswith(params["filter[name]"])
                ]
            )
        if path.endswith("/betaBuildLocalizations") and method == "GET":
            return 200, self.json(
                [{"id": f"loc-{k}", "attributes": {"locale": k, "whatsNew": v}} for k, v in self.localizations.items()]
            )
        if path == "/v1/betaBuildLocalizations" and method == "POST":
            attributes = payload["data"]["attributes"]
            self.localizations[attributes["locale"]] = attributes["whatsNew"]
            return 201, self.json({"id": "loc-new"})
        if path.endswith("/relationships/builds") and method == "POST":
            return 204, b""
        if path == "/v1/builds/new/betaAppReviewSubmission":
            return 200, self.json({"id": "sub0"} if self.existing_submission else None)
        raise AssertionError(f"unexpected {method} {path}")

    def number_page(self, params):
        page = int(params.get("cursor", "0"))
        size = -(-len(self.numbers) // self.pages) if self.numbers else 0
        chunk = self.numbers[page * size : (page + 1) * size] if size else []
        body: dict[str, object] = {"data": [{"id": f"b{i}", "attributes": {"version": n}} for i, n in enumerate(chunk)]}
        if page + 1 < self.pages:
            query = dict(params, cursor=str(page + 1))
            body["links"] = {"next": "https://api.appstoreconnect.apple.com/v1/builds?" + urllib.parse.urlencode(query)}
        return 200, json.dumps(body).encode()

    @staticmethod
    def json(data):
        return json.dumps({"data": data}).encode()

    def writes(self):
        return [(method, path) for method, path, _, _ in self.calls if method != "GET"]


class Clock:
    def __init__(self):
        self.now = NOW
        self.sleeps = []

    def __call__(self):
        return self.now

    def sleep(self, seconds):
        self.sleeps.append(seconds)
        self.now += seconds


def fake_git(_command, **_kwargs):
    return subprocess.CompletedProcess([], 0, stdout=TAGS, stderr="")


def env(tmp, **overrides):
    values = {
        "APP_STORE_CONNECT_KEY_ID": "ABCDE12345",
        "APP_STORE_CONNECT_ISSUER_ID": "issuer",
        "APP_STORE_CONNECT_PRIVATE_KEY": "-----BEGIN PRIVATE KEY-----\nsecret\n-----END PRIVATE KEY-----\n",
        "IOS_BUNDLE_ID": "xyz.example.gainer",
        "TESTFLIGHT_EXTERNAL_GROUP": "Extern",
        "GITHUB_OUTPUT": str(Path(tmp) / "output"),
        "GITHUB_STEP_SUMMARY": str(Path(tmp) / "summary"),
    }
    values.update(overrides)
    return values


class Run:
    def __init__(self, api, argv, **overrides):
        self.tmp = tempfile.TemporaryDirectory()
        self.clock = Clock()
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            self.code = refresh.main(
                argv,
                env=env(self.tmp.name, **overrides),
                transport=api,
                clock=self.clock,
                monotonic=self.clock,
                sleep=self.clock.sleep,
                sign=fake_sign,
                run=fake_git,
            )
        self.out = out.getvalue()
        path = Path(self.tmp.name)
        lines = self.read(path / "output").splitlines()
        self.outputs = {key: value for key, _, value in (line.partition("=") for line in lines)}
        self.summary = self.read(path / "summary")
        self.tmp.cleanup()

    @staticmethod
    def read(path):
        return path.read_text(encoding="utf-8") if path.exists() else ""


def decide(api, mode="schedule", **overrides):
    return Run(api, ["decide", "--mode", mode], **overrides)


def distribute(api, **overrides):
    return Run(api, ["distribute", "--version", "0.10.1", "--build-number", "813"], **overrides)


def assign(api, build_number="813", **overrides):
    return Run(api, ["assign", "--version", "0.10.1", "--build-number", build_number], **overrides)


class DecideTests(unittest.TestCase):
    def test_59_days_is_not_due(self):
        result = decide(FakeAsc(age_days=59))
        self.assertEqual(0, result.code, result.out)
        self.assertEqual(
            ("false", "false", "59"), (result.outputs["due"], result.outputs["upload"], result.outputs["age_days"])
        )

    def test_60_days_is_due(self):
        result = decide(FakeAsc(age_days=60))
        self.assertEqual(
            ("true", "true", "60"), (result.outputs["due"], result.outputs["upload"], result.outputs["age_days"])
        )

    def test_61_days_is_due(self):
        self.assertEqual("true", decide(FakeAsc(age_days=61)).outputs["upload"])

    def test_no_build_is_due(self):
        result = decide(FakeAsc(age_days=None))
        self.assertEqual(("true", ""), (result.outputs["due"], result.outputs["age_days"]))
        self.assertIn("no build yet", result.summary)

    def test_fresh_build_after_upload_is_not_due_again(self):
        # Two runs in a row: after an upload the newest build is 0 days old.
        self.assertEqual("false", decide(FakeAsc(age_days=0)).outputs["upload"])

    def test_newest_build_query_sorts_by_upload_date(self):
        api = FakeAsc()
        decide(api)
        params = next(c[2] for c in api.calls if c[2].get("sort"))
        self.assertEqual(("app1", "-uploadedDate", "1"), (params["filter[app]"], params["sort"], params["limit"]))

    def test_next_build_number_compares_numerically(self):
        api = FakeAsc(numbers=("3.1", "812.1"))
        result = decide(api)
        self.assertEqual(("813", "0.10.1"), (result.outputs["build_number"], result.outputs["version"]))
        params = next(c[2] for c in api.calls if "filter[preReleaseVersion.version]" in c[2])
        self.assertEqual("0.10.1", params["filter[preReleaseVersion.version]"])

    def test_first_build_of_a_version_is_1(self):
        self.assertEqual("1", decide(FakeAsc(numbers=())).outputs["build_number"])

    def test_build_numbers_are_read_across_pages(self):
        self.assertEqual("901", decide(FakeAsc(numbers=("900", "3", "12.1", "7"), pages=2)).outputs["build_number"])

    def test_build_number_above_9999_fails_before_any_output(self):
        result = decide(FakeAsc(numbers=("9999",)))
        self.assertEqual(1, result.code)
        self.assertIn("exceeds 9999", result.out)
        self.assertEqual({}, result.outputs)

    def test_build_number_matches_mobile_pattern(self):
        for numbers in ((), ("3.1", "812.1"), ("9998.99.99",)):
            self.assertRegex(refresh.next_build_number(numbers), r"^[1-9][0-9]{0,3}$")

    def test_missing_group_is_reported(self):
        result = decide(FakeAsc(), TESTFLIGHT_EXTERNAL_GROUP="")
        self.assertEqual(0, result.code, result.out)
        self.assertEqual("", result.outputs["group"])
        self.assertIn("not set", result.summary)

    def test_internal_group_fails(self):
        result = decide(FakeAsc(groups={"Extern": True}))
        self.assertEqual(1, result.code)
        self.assertIn("internal group", result.out)

    def test_unknown_group_fails(self):
        result = decide(FakeAsc(groups={"Extern-alt": False}))
        self.assertEqual(1, result.code)
        self.assertIn("found 0", result.out)

    def test_dry_run_only_reads_and_reports(self):
        api = FakeAsc(age_days=80)
        result = decide(api, mode="dry-run")
        self.assertEqual(0, result.code, result.out)
        self.assertEqual([], api.writes())
        self.assertEqual(("true", "false"), (result.outputs["due"], result.outputs["upload"]))
        for text in ("80 days", "0.10.1", "813", "Extern"):
            self.assertIn(text, result.summary)

    def test_manual_run_uploads_without_age_check(self):
        result = decide(FakeAsc(age_days=3), mode="manual")
        self.assertEqual(("false", "true"), (result.outputs["due"], result.outputs["upload"]))

    def test_version_falls_back_to_pubspec(self):
        self.assertEqual("1.2.3", refresh.marketing_version("", "name: app\nversion: 1.2.3+4\n"))


class DistributeTests(unittest.TestCase):
    def test_sets_whats_new_assigns_group_and_submits(self):
        api = FakeAsc()
        result = distribute(api)
        self.assertEqual(0, result.code, result.out)
        self.assertEqual(
            [
                ("POST", "/v1/betaBuildLocalizations"),
                ("POST", "/v1/betaGroups/group-Extern/relationships/builds"),
                ("POST", "/v1/betaAppReviewSubmissions"),
            ],
            api.writes(),
        )
        self.assertEqual(refresh.WHATS_NEW, api.localizations["de-DE"])
        bodies = {path: payload for method, path, _, payload in api.calls if method == "POST"}
        self.assertEqual(
            {"data": [{"type": "builds", "id": "new"}]}, bodies["/v1/betaGroups/group-Extern/relationships/builds"]
        )
        self.assertEqual(
            {"data": {"type": "builds", "id": "new"}},
            bodies["/v1/betaAppReviewSubmissions"]["data"]["relationships"]["build"],
        )
        self.assertIn("Beta review: submitted", result.summary)

    def test_without_group_only_sets_whats_new(self):
        api = FakeAsc()
        result = distribute(api, TESTFLIGHT_EXTERNAL_GROUP="")
        self.assertEqual(0, result.code, result.out)
        self.assertEqual([("POST", "/v1/betaBuildLocalizations")], api.writes())
        self.assertIn("not set", result.summary)

    def test_internal_group_fails_without_assignment(self):
        api = FakeAsc(groups={"Extern": True})
        result = distribute(api)
        self.assertEqual(1, result.code)
        self.assertNotIn("/v1/betaAppReviewSubmissions", [path for _, path in api.writes()])

    def test_existing_submission_on_409_is_success(self):
        result = distribute(FakeAsc(submit_status=409, existing_submission=True))
        self.assertEqual(0, result.code, result.out)
        self.assertIn("already submitted", result.summary)

    def test_409_without_submission_fails(self):
        result = distribute(FakeAsc(submit_status=409, existing_submission=False))
        self.assertEqual(1, result.code)
        self.assertIn("409", result.out)

    def test_existing_submission_on_422_invalid_qc_state_is_success(self):
        # #705: App Store Connect answers a repeated submission with 422 INVALID_QC_STATE.
        result = distribute(FakeAsc(submit_status=422, existing_submission=True))
        self.assertEqual(0, result.code, result.out)
        self.assertIn("already submitted", result.summary)

    def test_422_invalid_qc_state_without_submission_fails(self):
        result = distribute(FakeAsc(submit_status=422, existing_submission=False))
        self.assertEqual(1, result.code)
        self.assertIn("422", result.out)
        self.assertIn("INVALID_QC_STATE", result.out)

    def test_422_with_other_code_fails_without_reading_submission(self):
        api = FakeAsc(submit_status=422, existing_submission=True, submit_code="ENTITY_UNPROCESSABLE.OTHER")
        result = distribute(api)
        self.assertEqual(1, result.code)
        self.assertIn("422", result.out)
        self.assertIn("ENTITY_UNPROCESSABLE.OTHER", result.out)
        self.assertNotIn("/v1/builds/new/betaAppReviewSubmission", [path for _, path, _, _ in api.calls])

    def test_rejects_invalid_arguments(self):
        result = Run(FakeAsc(), ["distribute", "--version", "v1", "--build-number", "813"])
        self.assertEqual(1, result.code)

    def test_keeps_plain_build_numbers_only(self):
        # decide always computes a plain number; assign alone takes run_number.run_attempt (#652).
        result = Run(FakeAsc(), ["distribute", "--version", "0.10.1", "--build-number", "57.1"])
        self.assertEqual(1, result.code)


class AssignTests(unittest.TestCase):
    """Release and manual uploads (#652): external group only, What to Test stays untouched."""

    def localization_writes(self, api):
        return [path for _, path in api.writes() if "Localizations" in path]

    def test_waits_for_valid_build_assigns_group_and_submits(self):
        api = FakeAsc()
        result = assign(api)
        self.assertEqual(0, result.code, result.out)
        self.assertEqual(
            [("POST", "/v1/betaGroups/group-Extern/relationships/builds"), ("POST", "/v1/betaAppReviewSubmissions")],
            api.writes(),
        )
        params = next(c[2] for c in api.calls if "filter[version]" in c[2])
        self.assertEqual("813", params["filter[version]"])
        self.assertEqual("0.10.1", params["filter[preReleaseVersion.version]"])
        self.assertEqual({}, api.localizations)
        self.assertNotIn("betaBuildLocalizations", "".join(path for _, path, _, _ in api.calls))
        self.assertIn("## TestFlight: external group", result.summary)
        self.assertIn("Beta review: submitted", result.summary)

    def test_existing_submission_on_409_is_success(self):
        api = FakeAsc(submit_status=409, existing_submission=True)
        result = assign(api)
        self.assertEqual(0, result.code, result.out)
        self.assertIn("already submitted", result.summary)
        self.assertEqual([], self.localization_writes(api))

    def test_existing_submission_on_422_invalid_qc_state_is_success(self):
        api = FakeAsc(submit_status=422, existing_submission=True)
        result = assign(api)
        self.assertEqual(0, result.code, result.out)
        self.assertIn("already submitted", result.summary)

    def test_without_group_writes_nothing_and_notices(self):
        api = FakeAsc()
        result = assign(api, TESTFLIGHT_EXTERNAL_GROUP="")
        self.assertEqual(0, result.code, result.out)
        self.assertEqual([], api.writes())
        self.assertIn("::notice::TESTFLIGHT_EXTERNAL_GROUP is not set", result.out)
        self.assertIn("not set", result.summary)

    def test_internal_group_fails_without_assignment(self):
        api = FakeAsc(groups={"Extern": True})
        result = assign(api)
        self.assertEqual(1, result.code)
        self.assertIn("internal group", result.out)
        self.assertEqual([], api.writes())

    def test_accepts_the_run_number_build_of_a_release(self):
        # mobile.yml uploads run_number.run_attempt without a build_number override.
        for build_number in ("57.1", "57.1.2"):
            api = FakeAsc()
            result = assign(api, build_number=build_number)
            self.assertEqual(0, result.code, result.out)
            params = next(c[2] for c in api.calls if "filter[version]" in c[2])
            self.assertEqual(build_number, params["filter[version]"])

    def test_rejects_invalid_arguments(self):
        for version, build_number in (
            ("v1", "813"),
            ("0.10.1", "0"),
            ("0.10.1", "0.1"),
            ("0.10.1", "57.01"),
            ("0.10.1", "57.1.2.3"),
            ("0.10.1", "10000"),
        ):
            api = FakeAsc()
            result = Run(api, ["assign", "--version", version, "--build-number", build_number])
            self.assertEqual(1, result.code, build_number)
            self.assertEqual([], api.calls)


if __name__ == "__main__":
    unittest.main()
