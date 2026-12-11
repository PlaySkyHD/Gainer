"""Keep TestFlight builds testable (used by .github/workflows/testflight-refresh.yml).

TestFlight builds expire after 90 days. `decide` reads App Store Connect only (GET requests) and
decides whether a new build is due: the newest build of the app is at least AGE_THRESHOLD_DAYS
old, or there is none. It also computes the next build number of the target marketing version
and checks the external beta group. `distribute` runs after the upload: it waits until the build
is VALID, sets What to Test, adds the build to the external group and submits it for beta review.
`assign` does the same without What to Test, for release.yml and manual mobile.yml uploads.
The client and its helpers come from testflight_whats_new.py; no pip dependencies.
"""

import argparse
import os
import re
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import testflight_whats_new as asc

AGE_THRESHOLD_DAYS = 60
MAX_BUILD_MAJOR = 9999
WHATS_NEW = "Automatischer Testbuild vom aktuellen Entwicklungsstand, damit TestFlight nicht abläuft."
CREDENTIALS = ("APP_STORE_CONNECT_KEY_ID", "APP_STORE_CONNECT_ISSUER_ID", "APP_STORE_CONNECT_PRIVATE_KEY")
VERSION_TAG = re.compile(r"[0-9a-f]{40}\trefs/tags/v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)")
PUBSPEC_VERSION = re.compile(r"(?m)^version:\s*(\d+\.\d+\.\d+)(?:\+\d+)?\s*$")
MARKETING_VERSION = re.compile(r"(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)")
BUILD_NUMBER = re.compile(r"[1-9]\d{0,3}")
# CFBundleVersion as mobile.yml checks it; release and manual uploads use run_number.run_attempt.
UPLOADED_BUILD_NUMBER = re.compile(r"[1-9]\d{0,3}(?:\.(?:0|[1-9]\d?)){0,2}")
PAGE_LIMIT = 200
MAX_PAGES = 50
REPO_ROOT = Path(__file__).resolve().parents[1]
GET = "GET"
BUNDLE_ENV = "IOS_BUNDLE_ID"
GROUP_ENV = "TESTFLIGHT_EXTERNAL_GROUP"
# Code suffix of App Store Connect's 422 for a build already in beta review (#705).
INVALID_QC_STATE = "INVALID_QC_STATE"


def client_from(env, transport, clock, sleep, sign):
    missing = [name for name in (*CREDENTIALS, BUNDLE_ENV) if not env.get(name)]
    if missing:
        raise asc.TestFlightError(f"Missing environment variables: {', '.join(missing)}.")
    return asc.Client(*(env[name] for name in CREDENTIALS), transport=transport, clock=clock, sleep=sleep, sign=sign)


def attributes(item):
    return item.get("attributes", {})


def parse_time(value):
    return datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp()


def latest_build_age_days(client, app_id, now):
    """Whole days since the newest build of the app was uploaded, or None without any build."""
    path = asc.query(
        "/v1/builds",
        **{"filter[app]": app_id, "sort": "-uploadedDate", "fields[builds]": "uploadedDate,version", "limit": "1"},
    )
    _, data = client.call(GET, path)
    builds = data.get("data", [])
    if not builds:
        return None
    uploaded = attributes(builds[0]).get("uploadedDate")
    if not uploaded:
        raise asc.TestFlightError("The newest build has no uploadedDate.")
    return int((now - parse_time(uploaded)) // 86400)


def is_due(age_days):
    return age_days is None or age_days >= AGE_THRESHOLD_DAYS


def build_numbers(client, app_id, version):
    path = asc.query(
        "/v1/builds",
        **{
            "filter[app]": app_id,
            "filter[preReleaseVersion.version]": version,
            "fields[builds]": "version",
            "limit": str(PAGE_LIMIT),
        },
    )
    numbers = []
    for _ in range(MAX_PAGES):
        _, data = client.call(GET, path)
        numbers += [attributes(b).get("version", "") for b in data.get("data", [])]
        following = (data.get("links") or {}).get("next")
        if not following:
            return numbers
        if not following.startswith(asc.API + "/"):
            raise asc.TestFlightError("Unexpected pagination link from App Store Connect.")
        path = following[len(asc.API) :]
    raise asc.TestFlightError(f"More than {MAX_PAGES} pages of builds for version {version}.")


def next_build_number(numbers):
    """One more than the largest first component, compared numerically; 1 without builds."""
    majors = []
    for number in numbers:
        first = number.split(".", 1)[0]
        if not first.isdigit():
            raise asc.TestFlightError(f"Unexpected build number {number!r} in App Store Connect.")
        majors.append(int(first))
    candidate = max(majors, default=0) + 1
    if candidate > MAX_BUILD_MAJOR:
        raise asc.TestFlightError(
            f"The next build number {candidate} exceeds {MAX_BUILD_MAJOR}; "
            "release a new marketing version before the next TestFlight refresh."
        )
    return str(candidate)


def marketing_version(tags_output, pubspec_text):
    """Highest v* tag, else the pubspec.yaml version (same order as mobile.yml without input)."""
    found = [
        tuple(map(int, m.groups()))
        for line in tags_output.splitlines()
        for m in [VERSION_TAG.fullmatch(line.rstrip("\r"))]
        if m
    ]
    if found:
        return ".".join(map(str, max(found)))
    match = PUBSPEC_VERSION.search(pubspec_text)
    if not match:
        raise asc.TestFlightError("Could not read a marketing version from the v* tags or pubspec.yaml.")
    return match.group(1)


def read_marketing_version(root=REPO_ROOT, run=subprocess.run):
    result = run(
        ["git", "ls-remote", "--tags", "--refs", "origin", "refs/tags/v*"],
        cwd=root,
        capture_output=True,
        text=True,
        timeout=asc.HTTP_TIMEOUT,
        check=False,
    )
    if result.returncode != 0:
        raise asc.TestFlightError("git ls-remote could not list the v* tags.")
    pubspec = (Path(root) / "apps/mobile/pubspec.yaml").read_text(encoding="utf-8")
    return marketing_version(result.stdout, pubspec)


def find_group(client, app_id, name):
    """The external beta group with exactly this name; internal or missing groups are errors."""
    path = asc.query(
        "/v1/betaGroups",
        **{
            "filter[app]": app_id,
            "filter[name]": name,
            "fields[betaGroups]": "name,isInternalGroup",
            "limit": str(PAGE_LIMIT),
        },
    )
    _, data = client.call(GET, path)
    groups = [g for g in data.get("data", []) if attributes(g).get("name") == name]
    if len(groups) != 1:
        raise asc.TestFlightError(f"Expected exactly one beta group named {name!r}, found {len(groups)}.")
    if attributes(groups[0]).get("isInternalGroup"):
        raise asc.TestFlightError(
            f"Beta group {name!r} is an internal group; TESTFLIGHT_EXTERNAL_GROUP must name an external group."
        )
    return groups[0]["id"]


def add_to_group(client, group_id, build_id):
    payload = {"data": [{"type": "builds", "id": build_id}]}
    client.call("POST", f"/v1/betaGroups/{group_id}/relationships/builds", payload, accept=(204,))


def submit_for_review(client, build_id):
    payload = {
        "data": {
            "type": "betaAppReviewSubmissions",
            "relationships": {"build": {"data": {"type": "builds", "id": build_id}}},
        }
    }
    status, data = client.call("POST", "/v1/betaAppReviewSubmissions", payload, accept=(201, 409, 422))
    if status == 201:
        return "submitted"
    codes = [str(e.get("code") or "") for e in data.get("errors", []) if isinstance(e, dict)]
    shown = f"HTTP {status} {', '.join(codes)}".strip()
    # 422 INVALID_QC_STATE: App Store Connect's answer for a build already in beta review (#705).
    if status == 422 and not any(code.endswith(INVALID_QC_STATE) for code in codes):
        raise asc.TestFlightError(f"App Store Connect rejected the beta review submission ({shown}).")
    # 409 or 422 INVALID_QC_STATE: only an existing submission of this build counts as success.
    status, data = client.call(GET, f"/v1/builds/{build_id}/betaAppReviewSubmission", accept=(200, 404))
    if status == 200 and data.get("data"):
        return "already submitted"
    raise asc.TestFlightError(
        f"App Store Connect rejected the beta review submission ({shown}) and the build "
        "has no submission; check the beta app description and review information."
    )


def write_lines(path, lines):
    if path:
        with open(path, "a", encoding="utf-8") as handle:
            handle.write("".join(f"{line}\n" for line in lines))


def decide(env, mode, transport, clock, sleep, sign, run=subprocess.run, root=REPO_ROOT):
    client = client_from(env, transport, clock, sleep, sign)
    app_id, _ = asc.find_app(client, env[BUNDLE_ENV])
    age = latest_build_age_days(client, app_id, clock())
    due = is_due(age)
    version = read_marketing_version(root, run=run)
    build = next_build_number(build_numbers(client, app_id, version))
    group = env.get(GROUP_ENV, "").strip()
    if group:
        find_group(client, app_id, group)
    upload = {"schedule": due, "manual": True, "dry-run": False}[mode]
    outputs = {
        "due": str(due).lower(),
        "upload": str(upload).lower(),
        "build_number": build,
        "age_days": "" if age is None else str(age),
        "version": version,
        "group": group,
    }
    write_lines(env.get("GITHUB_OUTPUT"), [f"{key}={value}" for key, value in outputs.items()])
    age_text = "no build yet" if age is None else f"{age} days"
    summary = [
        "## TestFlight refresh: decision",
        "",
        f"- Mode: {mode}",
        f"- Newest build age: {age_text} (threshold {AGE_THRESHOLD_DAYS} days)",
        f"- Due: {'yes' if due else 'no'}",
        f"- Upload in this run: {'yes' if upload else 'no'}",
        f"- Target version: {version}",
        f"- Next build number: {build}",
        f"- External group: {group or 'not set (TESTFLIGHT_EXTERNAL_GROUP); no assignment or review submission'}",
    ]
    write_lines(env.get("GITHUB_STEP_SUMMARY"), summary)
    print("\n".join(summary[2:]))
    return outputs


def assign_external_group(client, env, app_id, build_id):
    """Assign the build to TESTFLIGHT_EXTERNAL_GROUP and submit it for beta review; summary lines."""
    group = env.get(GROUP_ENV, "").strip()
    if not group:
        print("::notice::TESTFLIGHT_EXTERNAL_GROUP is not set; the build was not assigned or submitted.")
        return ["- TESTFLIGHT_EXTERNAL_GROUP is not set: no group assignment and no beta review submission"]
    add_to_group(client, find_group(client, app_id, group), build_id)
    return [f"- Added to external group {group}", f"- Beta review: {submit_for_review(client, build_id)}"]


def check_build_args(version, build_number, pattern=BUILD_NUMBER, expected="a number from 1 to 9999"):
    if not MARKETING_VERSION.fullmatch(version) or not pattern.fullmatch(build_number):
        raise asc.TestFlightError(f"--version must be X.Y.Z and --build-number {expected}.")


def report(env, lines):
    write_lines(env.get("GITHUB_STEP_SUMMARY"), lines)
    print("\n".join(lines[2:]))


def distribute(env, version, build_number, transport, clock, monotonic, sleep, sign):
    check_build_args(version, build_number)
    client = client_from(env, transport, clock, sleep, sign)
    app_id, locale = asc.find_app(client, env[BUNDLE_ENV])
    build_id = asc.wait_for_build(client, app_id, version, build_number, clock=monotonic, sleep=sleep)
    action = asc.write_whats_new(client, build_id, locale, WHATS_NEW)
    asc.verify(client, build_id, locale, WHATS_NEW)
    lines = [
        "## TestFlight refresh: distribution",
        "",
        f"- Build: {version} ({build_number})",
        f"- What to Test {action} in {locale}",
    ]
    report(env, lines + assign_external_group(client, env, app_id, build_id))


def assign(env, version, build_number, transport, clock, monotonic, sleep, sign):
    """Release and manual uploads: external group and beta review only; What to Test stays as it is."""
    check_build_args(
        version,
        build_number,
        UPLOADED_BUILD_NUMBER,
        "a CFBundleVersion like 57.1 (major 1-9999, up to two more components 0-99)",
    )
    client = client_from(env, transport, clock, sleep, sign)
    app_id, _ = asc.find_app(client, env[BUNDLE_ENV])
    build_id = asc.wait_for_build(client, app_id, version, build_number, clock=monotonic, sleep=sleep)
    lines = ["## TestFlight: external group", "", f"- Build: {version} ({build_number})"]
    report(env, lines + assign_external_group(client, env, app_id, build_id))


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    commands = parser.add_subparsers(dest="command", required=True)
    decide_parser = commands.add_parser("decide")
    decide_parser.add_argument("--mode", choices=("schedule", "manual", "dry-run"), required=True)
    for name in ("distribute", "assign"):
        build_parser = commands.add_parser(name)
        build_parser.add_argument("--version", required=True)
        build_parser.add_argument("--build-number", required=True)
    return parser.parse_args(argv)


def main(
    argv=None,
    env=None,
    transport=asc.urllib_transport,
    clock=time.time,
    monotonic=time.monotonic,
    sleep=time.sleep,
    sign=asc.sign_es256,
    run=subprocess.run,
):
    args = parse_args(argv)
    env = os.environ if env is None else env
    try:
        if args.command == "decide":
            decide(env, args.mode, transport, clock, sleep, sign, run=run)
        else:
            command = distribute if args.command == "distribute" else assign
            command(env, args.version, args.build_number, transport, clock, monotonic, sleep, sign)
    except (asc.TestFlightError, ValueError, KeyError, OSError, subprocess.SubprocessError) as error:
        print(f"::error::{error}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
