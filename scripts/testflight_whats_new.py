"""Set "What to Test" of the release build in TestFlight (used by .github/workflows/release.yml).

Reads the app notes from APP_NOTES, waits until App Store Connect has processed the build
(processingState VALID), writes the text to the beta build localization of the app's primary
locale (PATCH an existing one, else POST; on 409 read again and PATCH) and reads it back.
Authentication is a fresh ES256 JWT per request, signed with openssl; no pip dependencies.
Neither the private key nor a token is ever printed.
"""

import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import release_app_notes

API = "https://api.appstoreconnect.apple.com"
AUDIENCE = "appstoreconnect-v1"
TOKEN_LIFETIME = 600
HTTP_TIMEOUT = 30
RETRIES = 3
POLL_INTERVAL = 60
PROCESSING_TIMEOUT = 45 * 60
LOCALIZATION = "betaBuildLocalizations"
REQUIRED_ENV = (
    "APP_STORE_CONNECT_KEY_ID",
    "APP_STORE_CONNECT_ISSUER_ID",
    "APP_STORE_CONNECT_PRIVATE_KEY",
    "IOS_BUNDLE_ID",
    "APP_MARKETING_VERSION",
    "APP_BUILD_NUMBER",
    "APP_NOTES",
)


class TestFlightError(Exception):
    pass


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def _der_int(der, offset):
    if der[offset] != 0x02:
        raise TestFlightError("Unexpected ECDSA signature encoding.")
    length = der[offset + 1]
    value = der[offset + 2 : offset + 2 + length]
    return value, offset + 2 + length


def der_to_jose(der):
    """Convert an ASN.1 DER ECDSA signature to the 64-byte JOSE form r||s."""
    if len(der) < 8 or der[0] != 0x30:
        raise TestFlightError("Unexpected ECDSA signature encoding.")
    offset = 3 if der[1] & 0x80 else 2
    r, offset = _der_int(der, offset)
    s, _ = _der_int(der, offset)
    parts = [value.lstrip(b"\x00") for value in (r, s)]
    if any(len(value) > 32 for value in parts):
        raise TestFlightError("Unexpected ECDSA signature length.")
    return b"".join(value.rjust(32, b"\x00") for value in parts)


def sign_es256(private_key, message, run=subprocess.run):
    """Sign with openssl via a temporary key file (mode 600), removed in any case."""
    handle, path = tempfile.mkstemp(suffix=".p8")
    try:
        os.fchmod(handle, 0o600)
        with os.fdopen(handle, "w", encoding="utf-8") as key_file:
            key_file.write(private_key)
        result = run(
            ["openssl", "dgst", "-sha256", "-sign", path],
            input=message,
            capture_output=True,
            timeout=HTTP_TIMEOUT,
            check=False,
        )
        if result.returncode != 0:
            raise TestFlightError("openssl could not sign the App Store Connect token; check the private key.")
        return der_to_jose(result.stdout)
    finally:
        Path(path).unlink(missing_ok=True)


def make_jwt(key_id, issuer, private_key, now, sign=sign_es256):
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    claims = {"iss": issuer, "iat": int(now), "exp": int(now) + TOKEN_LIFETIME, "aud": AUDIENCE}
    signing_input = ".".join(b64url(json.dumps(part, separators=(",", ":")).encode()) for part in (header, claims))
    return f"{signing_input}.{b64url(sign(private_key, signing_input.encode('ascii')))}"


def urllib_transport(method, url, headers, body):
    request = urllib.request.Request(url, data=body, headers=headers, method=method)  # noqa: S310 (fixed https host)
    try:
        with urllib.request.urlopen(request, timeout=HTTP_TIMEOUT) as response:  # noqa: S310 (fixed https host)
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.read()


def api_errors(raw):
    try:
        errors = json.loads(raw or b"{}").get("errors", [])
    except (ValueError, AttributeError):
        return ""
    parts = [f"{e.get('code', '')}: {e.get('detail', '')}" for e in errors if isinstance(e, dict)]
    return "; ".join(parts)[:1000]


class Client:
    def __init__(
        self,
        key_id,
        issuer,
        private_key,
        transport=urllib_transport,
        clock=time.time,
        sleep=time.sleep,
        sign=sign_es256,
    ):
        self._credentials = (key_id, issuer, private_key)
        self._transport, self._clock, self._sleep, self._sign = transport, clock, sleep, sign

    def call(self, method, path, payload=None, accept=(200,)):
        """Return (status, json). Retries 429/5xx and network errors up to RETRIES times."""
        body = json.dumps(payload).encode() if payload is not None else None
        for attempt in range(RETRIES + 1):
            status, raw = self._send(method, path, body)
            if status in accept:
                return status, json.loads(raw) if raw else {}
            if not self._retryable(status) or attempt == RETRIES:
                break
            self._sleep(2**attempt * 5)
        shown = "network error" if status is None else f"HTTP {status}"
        detail = api_errors(raw) if status is not None else ""
        raise TestFlightError(f"App Store Connect {method} {path.split('?', 1)[0]} failed: {shown} {detail}".strip())

    def _send(self, method, path, body):
        token = make_jwt(*self._credentials, self._clock(), sign=self._sign)
        headers = {"Authorization": f"Bearer {token}", "Accept": "application/json"}
        if body is not None:
            headers["Content-Type"] = "application/json"
        try:
            return self._transport(method, API + path, headers, body)
        except OSError:
            return None, b""

    @staticmethod
    def _retryable(status):
        return status is None or status == 429 or status >= 500


def query(path, **params):
    return f"{path}?{urllib.parse.urlencode(params)}"


def find_app(client, bundle_id):
    _, data = client.call(
        "GET", query("/v1/apps", **{"filter[bundleId]": bundle_id, "fields[apps]": "primaryLocale,bundleId"})
    )
    apps = [a for a in data.get("data", []) if a.get("attributes", {}).get("bundleId") == bundle_id]
    if len(apps) != 1:
        raise TestFlightError(f"Expected exactly one app for the bundle ID, found {len(apps)}.")
    locale = apps[0]["attributes"].get("primaryLocale")
    if not locale:
        raise TestFlightError("The app has no primary locale in App Store Connect.")
    return apps[0]["id"], locale


def build_state(client, app_id, marketing_version, build_number):
    path = query(
        "/v1/builds",
        **{
            "filter[app]": app_id,
            "filter[version]": build_number,
            "filter[preReleaseVersion.version]": marketing_version,
            "fields[builds]": "processingState,version",
            "limit": "2",
        },
    )
    _, data = client.call("GET", path)
    builds = data.get("data", [])
    if len(builds) > 1:
        raise TestFlightError(f"Found more than one build {marketing_version} ({build_number}).")
    if not builds:
        return None, None
    return builds[0]["id"], builds[0].get("attributes", {}).get("processingState")


def wait_for_build(
    client,
    app_id,
    marketing_version,
    build_number,
    clock=time.monotonic,
    sleep=time.sleep,
    timeout=PROCESSING_TIMEOUT,
    interval=POLL_INTERVAL,
):
    deadline = clock() + timeout
    while True:
        build_id, state = build_state(client, app_id, marketing_version, build_number)
        if state == "VALID":
            return build_id
        if state in ("FAILED", "INVALID"):
            raise TestFlightError(f"Build {marketing_version} ({build_number}) is {state} in App Store Connect.")
        if clock() >= deadline:
            raise TestFlightError(
                f"Build {marketing_version} ({build_number}) was not VALID within "
                f"{timeout // 60} minutes (last state: {state or 'not found'})."
            )
        print(f"Build {marketing_version} ({build_number}): {state or 'not found yet'}, waiting {interval} s.")
        sleep(interval)


def localization(client, build_id, locale):
    path = query(
        f"/v1/builds/{build_id}/{LOCALIZATION}", **{"fields[betaBuildLocalizations]": "locale,whatsNew", "limit": "200"}
    )
    _, data = client.call("GET", path)
    return next((item for item in data.get("data", []) if item.get("attributes", {}).get("locale") == locale), None)


def patch(client, localization_id, text):
    payload = {"data": {"type": LOCALIZATION, "id": localization_id, "attributes": {"whatsNew": text}}}
    client.call("PATCH", f"/v1/{LOCALIZATION}/{localization_id}", payload)


def write_whats_new(client, build_id, locale, text):
    existing = localization(client, build_id, locale)
    if existing:
        patch(client, existing["id"], text)
        return "updated"
    payload = {
        "data": {
            "type": LOCALIZATION,
            "attributes": {"locale": locale, "whatsNew": text},
            "relationships": {"build": {"data": {"type": "builds", "id": build_id}}},
        }
    }
    status, _ = client.call("POST", f"/v1/{LOCALIZATION}", payload, accept=(201, 409))
    if status == 201:
        return "created"
    # Created concurrently (or by a retried POST): read again and update.
    existing = localization(client, build_id, locale)
    if not existing:
        raise TestFlightError(f"App Store Connect reported a conflict, but no {locale} localization exists.")
    patch(client, existing["id"], text)
    return "updated"


def verify(client, build_id, locale, text):
    stored = localization(client, build_id, locale)
    if not stored or stored.get("attributes", {}).get("whatsNew") != text:
        raise TestFlightError(f"Reading back the {locale} What to Test text did not return the expected text.")


def read_env(env):
    missing = [name for name in REQUIRED_ENV if not env.get(name)]
    if missing:
        raise TestFlightError(f"Missing environment variables: {', '.join(missing)}.")
    try:
        notes = json.loads(env["APP_NOTES"])
    except ValueError as error:
        raise TestFlightError("APP_NOTES is not valid JSON.") from error
    if not isinstance(notes, dict) or notes.get("version") != env["APP_MARKETING_VERSION"]:
        raise TestFlightError("APP_NOTES does not belong to APP_MARKETING_VERSION.")
    if not re.fullmatch(r"[0-9.]+", env["APP_BUILD_NUMBER"]):
        raise TestFlightError("APP_BUILD_NUMBER must be numeric.")
    return notes


def run(env, transport=urllib_transport, clock=time.time, monotonic=time.monotonic, sleep=time.sleep, sign=sign_es256):
    notes = read_env(env)
    text = release_app_notes.whats_new_text(notes)
    if not text:
        print("No user-facing notes; What to Test stays unchanged.")
        return
    client = Client(
        env["APP_STORE_CONNECT_KEY_ID"],
        env["APP_STORE_CONNECT_ISSUER_ID"],
        env["APP_STORE_CONNECT_PRIVATE_KEY"],
        transport=transport,
        clock=clock,
        sleep=sleep,
        sign=sign,
    )
    app_id, locale = find_app(client, env["IOS_BUNDLE_ID"])
    version, build = env["APP_MARKETING_VERSION"], env["APP_BUILD_NUMBER"]
    build_id = wait_for_build(client, app_id, version, build, clock=monotonic, sleep=sleep)
    action = write_whats_new(client, build_id, locale, text)
    verify(client, build_id, locale, text)
    print(f"What to Test for {version} ({build}) {action} in {locale} ({len(text)} characters).")


def main(env=None, **kwargs):
    try:
        run(os.environ if env is None else env, **kwargs)
    except (TestFlightError, ValueError, KeyError) as error:
        print(f"::error::{error}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
