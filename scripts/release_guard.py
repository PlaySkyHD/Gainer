"""Validate and publish a Gainer release (used by .github/workflows/release.yml).

Validate mode checks version, SHA, existing tags and the draft release notes written by the
release skill, and derives the user-facing app notes (release_app_notes.py) for the app build and
TestFlight. Publish mode creates the tag and publishes the draft, then reads both back.
Every API failure fails the run: an unreadable release list never counts as "no release".
"""
import argparse
import os
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import github_api  # noqa: E402
import release_app_notes  # noqa: E402

VERSION = re.compile(r"v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)")
SHA = re.compile(r"[0-9a-f]{40}")
TAG_REF = "refs/tags/"
REPO = re.compile(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+")
BASE_VERSION = (0, 1, 0)  # pubspec.yaml version used by the manual uploads before the first release
SKILL_HINT = "Prepare the release with the agent skill 'release'."


class GuardError(Exception):
    pass


def marker(version, sha):
    return f"<!-- gainer-release-notes: {version} sha={sha} -->"


def parse_version(value):
    match = VERSION.fullmatch(value)
    return tuple(int(part) for part in match.groups()) if match else None


def tag_versions(request, repo):
    refs = request("GET", f"repos/{repo}/git/matching-refs/tags/v")
    if not isinstance(refs, list):
        raise GuardError("Could not read the existing release tags.")
    tags = {}
    for ref in refs:
        name = ref.get("ref", "") if isinstance(ref, dict) else ""
        tag = name.removeprefix(TAG_REF)
        version = parse_version(tag)
        if name.startswith(TAG_REF) and version:
            tags[tag] = version
    return tags


def list_releases(request, repo):
    releases, page = [], 1
    while True:
        batch = request("GET", f"repos/{repo}/releases?per_page=100&page={page}")
        if not isinstance(batch, list):
            raise GuardError("Could not read the release list.")
        releases.extend(batch)
        if len(batch) < 100:
            return releases
        page += 1


def check_notes(body, version, sha):
    lines = (body or "").strip().splitlines()
    if not lines:
        raise GuardError(f"The draft release {version} has no notes. {SKILL_HINT}")
    if lines[0].strip() != marker(version, sha):
        raise GuardError(f"The draft notes do not start with the marker for {version} and {sha}. {SKILL_HINT}")
    if not any(line.strip() for line in lines[1:]):
        raise GuardError(f"The draft notes for {version} contain only the marker. {SKILL_HINT}")


def validate(request, repo, version, sha):
    if not parse_version(version):
        raise GuardError("The version must look like vMAJOR.MINOR.PATCH, for example v0.2.0.")
    if not SHA.fullmatch(sha):
        raise GuardError("The SHA must be a full 40-character lowercase commit SHA.")
    tags = tag_versions(request, repo)
    if version in tags:
        raise GuardError(f"The tag {version} already exists.")
    highest = max(tags.values(), default=BASE_VERSION)
    if parse_version(version) <= highest:
        shown = "v" + ".".join(map(str, highest))
        raise GuardError(f"The version {version} must be greater than {shown}.")
    matches = [r for r in list_releases(request, repo) if isinstance(r, dict) and r.get("tag_name") == version]
    drafts = [r for r in matches if r.get("draft") is True]
    if len(matches) != 1 or len(drafts) != 1:
        raise GuardError(f"Expected exactly one draft release for {version}, found {len(drafts)} "
                         f"draft(s) among {len(matches)} release(s). {SKILL_HINT}")
    body = drafts[0].get("body")
    check_notes(body, version, sha)
    notes = release_app_notes.app_notes(body, version)
    return {"marketing_version": version[1:], "release_id": str(drafts[0]["id"]),
            "app_notes": release_app_notes.to_json(notes),
            "has_app_notes": "true" if notes["sections"] else "false"}


def tag_target(request, repo, version):
    refs = request("GET", f"repos/{repo}/git/matching-refs/tags/{version}")
    if not isinstance(refs, list):
        raise GuardError("Could not read the release tag.")
    for ref in refs:
        if isinstance(ref, dict) and ref.get("ref") == TAG_REF + version:
            return ref.get("object", {}).get("sha")
    return None


def publish(request, repo, version, sha, release_id):
    if not parse_version(version) or not SHA.fullmatch(sha) or not release_id.isdigit():
        raise GuardError("Invalid version, SHA or release id for publishing.")
    # A rerun of this job after a partial publish finds the tag already on the SHA.
    existing = tag_target(request, repo, version)
    if existing is None:
        request("POST", f"repos/{repo}/git/refs", {"ref": TAG_REF + version, "sha": sha})
    elif existing != sha:
        raise GuardError(f"The tag {version} already exists and points to {existing}, not {sha}.")
    request("PATCH", f"repos/{repo}/releases/{release_id}", {"draft": False})
    ref = request("GET", f"repos/{repo}/git/ref/tags/{version}")
    target = ref.get("object", {}) if isinstance(ref, dict) else {}
    if target.get("type") != "commit" or target.get("sha") != sha:
        raise GuardError(f"The tag {version} does not point to {sha} after publishing.")
    release = request("GET", f"repos/{repo}/releases/{release_id}")
    if not isinstance(release, dict) or release.get("draft") is not False or release.get("tag_name") != version:
        raise GuardError(f"The release {version} is still a draft or has another tag after publishing.")
    return {"release_url": str(release.get("html_url", ""))}


def write_outputs(values):
    path = os.environ.get("GITHUB_OUTPUT")
    if path:
        with open(path, "a", encoding="utf-8") as handle:
            for key, value in values.items():
                handle.write(f"{key}={value}\n")


def main(argv=None, request=github_api.request):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--sha", required=True)
    parser.add_argument("--publish", action="store_true", help="Create the tag and publish the draft")
    parser.add_argument("--release-id", default="")
    args = parser.parse_args(argv)
    try:
        if not REPO.fullmatch(args.repo):
            raise GuardError("The repository must be owner/name.")
        if args.publish:
            values = publish(request, args.repo, args.version, args.sha, args.release_id)
        else:
            values = validate(request, args.repo, args.version, args.sha)
    except (GuardError, OSError, ValueError) as error:
        print(f"::error::{github_api.diagnostic(error)}")
        return 1
    write_outputs(values)
    for key, value in values.items():
        print(f"{key}={value}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
