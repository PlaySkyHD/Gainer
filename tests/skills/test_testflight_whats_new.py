"""TestFlight What to Test script against a faked App Store Connect API (AC 5 of #596), offline."""

import base64
import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import testflight_whats_new as tf  # noqa: E402

NOTES = {"version": "0.3.0", "sections": [{"title": "Neu und verbessert", "items": ["Heatmap."]}]}
TEXT = "Neu und verbessert:\n• Heatmap."


def fake_sign(_key, _message):
    return b"\x01" * 64


class FakeAsc:
    """Minimal App Store Connect: one app, one build with a scripted processing state sequence."""

    def __init__(self, states=("VALID",), localizations=None, post_status=201, readback=None, failures=None):
        self.states = list(states)
        self.localizations = dict(localizations or {})
        self.post_status = post_status
        self.readback = readback
        self.failures = list(failures or [])
        self.calls = []
        self.headers = []

    def __call__(self, method, url, headers, body):
        parsed = urllib.parse.urlsplit(url)
        params = dict(urllib.parse.parse_qsl(parsed.query))
        payload = json.loads(body) if body else None
        self.calls.append((method, parsed.path, params, payload))
        self.headers.append(headers)
        if self.failures:
            return self.failures.pop(0), json.dumps({"errors": [{"code": "X", "detail": "busy"}]}).encode()
        return self.route(method, parsed.path, params, payload)

    def route(self, method, path, params, payload):
        if path == "/v1/apps":
            return 200, self.json(
                [{"id": "app1", "attributes": {"bundleId": params["filter[bundleId]"], "primaryLocale": "de-DE"}}]
            )
        if path == "/v1/builds":
            state = self.states.pop(0) if len(self.states) > 1 else self.states[0]
            builds = [] if state is None else [{"id": "build1", "attributes": {"processingState": state}}]
            return 200, self.json(builds)
        if path.endswith("/betaBuildLocalizations") and method == "GET":
            return 200, self.json(
                [
                    {"id": f"loc-{locale}", "attributes": {"locale": locale, "whatsNew": text}}
                    for locale, text in self.localizations.items()
                ]
            )
        if method == "PATCH":
            locale = path.rsplit("loc-", 1)[1]
            self.localizations[locale] = self.readback or payload["data"]["attributes"]["whatsNew"]
            return 200, self.json({})
        if method == "POST":
            return self.post(payload)
        raise AssertionError(f"unexpected {method} {path}")

    def post(self, payload):
        attributes = payload["data"]["attributes"]
        if self.post_status == 409:
            self.localizations[attributes["locale"]] = "old"
            return 409, json.dumps({"errors": [{"code": "ENTITY_ERROR", "detail": "exists"}]}).encode()
        self.localizations[attributes["locale"]] = self.readback or attributes["whatsNew"]
        return 201, self.json({"id": "loc-new"})

    @staticmethod
    def json(data):
        return json.dumps({"data": data}).encode()

    def writes(self):
        return [(method, path) for method, path, _, _ in self.calls if method != "GET"]


class Clock:
    def __init__(self):
        self.now = 1000.0
        self.sleeps = []

    def __call__(self):
        return self.now

    def sleep(self, seconds):
        self.sleeps.append(seconds)
        self.now += seconds


def env(**overrides):
    values = {
        "APP_STORE_CONNECT_KEY_ID": "ABCDE12345",
        "APP_STORE_CONNECT_ISSUER_ID": "issuer",
        "APP_STORE_CONNECT_PRIVATE_KEY": "-----BEGIN PRIVATE KEY-----\nsecret\n-----END PRIVATE KEY-----\n",
        "IOS_BUNDLE_ID": "xyz.example.gainer",
        "APP_MARKETING_VERSION": "0.3.0",
        "APP_BUILD_NUMBER": "42.1",
        "APP_NOTES": json.dumps(NOTES),
    }
    values.update(overrides)
    return values


def run(api, values=None):
    clock = Clock()
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        code = tf.main(values or env(), transport=api, clock=clock, monotonic=clock, sleep=clock.sleep, sign=fake_sign)
    return code, out.getvalue(), clock


class FlowTests(unittest.TestCase):
    def test_waits_through_processing_until_valid_then_creates(self):
        api = FakeAsc(states=(None, "PROCESSING", "VALID"))
        code, out, clock = run(api)
        self.assertEqual(0, code, out)
        self.assertEqual([60, 60], clock.sleeps)
        self.assertEqual([("POST", "/v1/betaBuildLocalizations")], api.writes())
        post = next(c for c in api.calls if c[0] == "POST")[3]["data"]
        self.assertEqual({"locale": "de-DE", "whatsNew": TEXT}, post["attributes"])
        self.assertEqual({"data": {"type": "builds", "id": "build1"}}, post["relationships"]["build"])
        self.assertEqual(TEXT, api.localizations["de-DE"])

    def test_build_query_filters_app_build_number_and_version(self):
        api = FakeAsc()
        run(api)
        params = next(c[2] for c in api.calls if c[1] == "/v1/builds")
        self.assertEqual(
            ("app1", "42.1", "0.3.0"),
            (params["filter[app]"], params["filter[version]"], params["filter[preReleaseVersion.version]"]),
        )

    def test_existing_localization_is_patched(self):
        api = FakeAsc(localizations={"de-DE": "alt", "en-US": "old"})
        code, out, _ = run(api)
        self.assertEqual(0, code, out)
        self.assertEqual([("PATCH", "/v1/betaBuildLocalizations/loc-de-DE")], api.writes())
        self.assertEqual("old", api.localizations["en-US"])

    def test_conflict_on_create_reads_again_and_patches(self):
        api = FakeAsc(post_status=409)
        code, out, _ = run(api)
        self.assertEqual(0, code, out)
        self.assertEqual(
            [("POST", "/v1/betaBuildLocalizations"), ("PATCH", "/v1/betaBuildLocalizations/loc-de-DE")], api.writes()
        )
        self.assertEqual(TEXT, api.localizations["de-DE"])

    def test_failed_build_fails_without_writing(self):
        for state in ("FAILED", "INVALID"):
            api = FakeAsc(states=("PROCESSING", state))
            code, out, _ = run(api)
            self.assertEqual(1, code)
            self.assertIn(state, out)
            self.assertEqual([], api.writes())

    def test_timeout_after_45_minutes(self):
        api = FakeAsc(states=("PROCESSING",))
        code, out, clock = run(api)
        self.assertEqual(1, code)
        self.assertIn("not VALID within 45 minutes", out)
        self.assertEqual(45, len(clock.sleeps))
        self.assertEqual([], api.writes())

    def test_mismatching_readback_fails(self):
        api = FakeAsc(readback="anders")
        code, out, _ = run(api)
        self.assertEqual(1, code)
        self.assertIn("Reading back", out)

    def test_retries_server_errors_with_backoff(self):
        api = FakeAsc(failures=[503, 429])
        code, out, clock = run(api)
        self.assertEqual(0, code, out)
        self.assertEqual([5, 10], clock.sleeps)

    def test_gives_up_after_three_retries_with_api_detail(self):
        api = FakeAsc(failures=[500, 500, 500, 500])
        code, out, _ = run(api)
        self.assertEqual(1, code)
        self.assertIn("HTTP 500 X: busy", out)
        self.assertEqual(4, len(api.calls))

    def test_client_error_is_not_retried(self):
        api = FakeAsc(failures=[401])
        code, out, clock = run(api)
        self.assertEqual(1, code)
        self.assertIn("HTTP 401", out)
        self.assertEqual([], clock.sleeps)

    def test_notes_for_other_version_fail_before_any_request(self):
        api = FakeAsc()
        code, out, _ = run(api, env(APP_MARKETING_VERSION="0.4.0"))
        self.assertEqual(1, code)
        self.assertIn("APP_NOTES", out)
        self.assertEqual([], api.calls)

    def test_empty_notes_change_nothing(self):
        api = FakeAsc()
        code, _, _ = run(api, env(APP_NOTES=json.dumps({"version": "0.3.0", "sections": []})))
        self.assertEqual(0, code)
        self.assertEqual([], api.calls)

    def test_fresh_token_per_request_and_no_secret_in_output(self):
        api = FakeAsc(failures=[401])
        _, out, _ = run(api)
        self.assertNotIn("secret", out)
        self.assertNotIn("Bearer", out)
        api = FakeAsc()
        _, out, _ = run(api)
        self.assertTrue(all(h["Authorization"].startswith("Bearer ") for h in api.headers))
        self.assertNotIn("secret", out)
        self.assertNotIn(api.headers[0]["Authorization"].split(" ", 1)[1], out)


def decode(part):
    return json.loads(base64.urlsafe_b64decode(part + "=" * (-len(part) % 4)))


class JwtTests(unittest.TestCase):
    temp: tempfile.TemporaryDirectory
    key_path: Path
    public_path: Path
    key: str

    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        root = Path(cls.temp.name)
        cls.key_path = root / "key.p8"
        cls.public_path = root / "key.pub"
        subprocess.run(
            [
                "openssl",
                "genpkey",
                "-algorithm",
                "EC",
                "-pkeyopt",
                "ec_paramgen_curve:P-256",
                "-out",
                str(cls.key_path),
            ],
            check=True,
            capture_output=True,
        )
        subprocess.run(
            ["openssl", "pkey", "-in", str(cls.key_path), "-pubout", "-out", str(cls.public_path)],
            check=True,
            capture_output=True,
        )
        cls.key = cls.key_path.read_text()

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def test_header_and_claims(self):
        token = tf.make_jwt("ABCDE12345", "issuer-id", self.key, 1_700_000_000.7)
        header, claims, _ = token.split(".")
        self.assertEqual({"alg": "ES256", "kid": "ABCDE12345", "typ": "JWT"}, decode(header))
        self.assertEqual(
            {"iss": "issuer-id", "iat": 1_700_000_000, "exp": 1_700_000_600, "aud": "appstoreconnect-v1"},
            decode(claims),
        )

    def test_signature_verifies_with_openssl(self):
        token = tf.make_jwt("ABCDE12345", "issuer-id", self.key, 1_700_000_000)
        signing_input, signature = token.rsplit(".", 1)
        raw = base64.urlsafe_b64decode(signature + "=" * (-len(signature) % 4))
        self.assertEqual(64, len(raw))
        der = self.jose_to_der(raw)
        with tempfile.TemporaryDirectory() as temp:
            sig_path = Path(temp) / "sig"
            sig_path.write_bytes(der)
            result = subprocess.run(
                ["openssl", "dgst", "-sha256", "-verify", str(self.public_path), "-signature", str(sig_path)],
                input=signing_input.encode(),
                capture_output=True,
                check=False,
            )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)

    def test_temporary_key_file_is_private_and_removed(self):
        seen: dict = {}

        def fake_openssl(args, **_):
            path = Path(args[-1])
            seen["mode"] = path.stat().st_mode & 0o777
            seen["path"] = path
            return subprocess.CompletedProcess(args, 1, b"", b"")

        with self.assertRaises(tf.TestFlightError):
            tf.sign_es256(self.key, b"x", run=fake_openssl)
        self.assertEqual(0o600, seen["mode"])
        self.assertFalse(seen["path"].exists())

    @staticmethod
    def jose_to_der(raw):
        def integer(value):
            value = value.lstrip(b"\x00") or b"\x00"
            if value[0] & 0x80:
                value = b"\x00" + value
            return b"\x02" + bytes([len(value)]) + value

        body = integer(raw[:32]) + integer(raw[32:])
        return b"\x30" + bytes([len(body)]) + body


if __name__ == "__main__":
    unittest.main()
