"""Collect what changed since the last release tag, as JSON for the release skill.

Reads archived OpenSpec changes added between the highest semver tag v* (merged into the target)
and the target, plus merged pull requests in that range whose merge commit adds no archived
change. Also lists open post-merge verifications ("Nachweis nach Merge") of any issue, regardless
of the release range, and whether their merge commit is in the target. Fails with a non-zero exit
instead of returning an empty list when anything is unreadable.
"""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import quote

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
import github_api

TAG = re.compile(r"v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)")
PROPOSAL = re.compile(r"openspec/changes/archive/([^/]+)/proposal\.md")
ARCHIVE_GLOB = "openspec/changes/archive/*/proposal.md"
DATE_PREFIX = re.compile(r"\d{4}-\d{2}-\d{2}-")
PUBSPEC_VERSION = re.compile(r"(?m)^version:\s*(\d+)\.(\d+)\.(\d+)(?:\+\d+)?\s*$")
SHA = re.compile(r"[0-9a-f]{40}")
EVIDENCE_PREFIX = "**Nachweis nach Merge: "
PENDING_MARKER = "**Nachweis nach Merge: offen (wartet auf Release, Merge "
# Only unquoted lines count, so a marker quoted in a later comment neither opens nor closes.
EVIDENCE_LINE = re.compile(rf"(?m)^{re.escape(EVIDENCE_PREFIX)}")
PENDING_LINE = re.compile(rf"{re.escape(PENDING_MARKER)}([^)\s]+)\)\.\*\*")
# Broad pre-filter: the search index lags and matches phrases loosely; the line check decides.
EVIDENCE_SEARCH = '"Nachweis nach Merge" in:comments'
DETAILS_LIMIT = 1500
PAGE_SIZE = 100
NUMBER = "number"
HTML_URL = "html_url"
TITLE = "title"
# The repository is public: only comments of its owner, members and collaborators count.
TRUSTED_AUTHORS = frozenset({"OWNER", "MEMBER", "COLLABORATOR"})
REPO_URL = re.compile(r"github\.com[:/]([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(?:\.git)?/?$")


class CollectError(Exception):
    pass


def git(cwd, *args):
    result = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, timeout=120, check=False)
    if result.returncode != 0:
        raise CollectError(f"git {args[0]} failed: {result.stderr.strip()[:500]}")
    return result.stdout


def commit_sha(cwd, revision):
    """Resolve an untrusted revision over stdin, so it never becomes a git argument; None if unknown."""
    result = subprocess.run(
        ["git", "cat-file", "--batch-check=%(objectname) %(objecttype)"],
        cwd=cwd,
        input=f"{revision}^{{commit}}\n",
        capture_output=True,
        text=True,
        timeout=120,
        check=False,
    )
    if result.returncode != 0:
        raise CollectError(f"git cat-file failed: {result.stderr.strip()[:500]}")
    fields = result.stdout.split()
    if len(fields) != 2 or fields[1] != "commit" or not SHA.fullmatch(fields[0]):
        return None
    return fields[0]


def resolve_commit(cwd, target):
    sha = commit_sha(cwd, target)
    if sha is None:
        raise CollectError(f"git rev-parse failed: unknown target {target!r}")
    return sha


def resolve_repo(cwd, repo):
    if repo:
        return repo
    match = REPO_URL.search(git(cwd, "remote", "get-url", "origin").strip())
    if not match:
        raise CollectError("Could not derive owner/name from origin; pass --repo.")
    return match.group(1)


def last_tag(cwd, target_sha):
    versions = {}
    for name in git(cwd, "tag", "--list", "v*", "--merged", target_sha).split():
        match = TAG.fullmatch(name)
        if match:
            versions[name] = tuple(int(part) for part in match.groups())
    if not versions:
        return None, None
    name = max(versions, key=lambda tag: versions[tag])
    return name, versions[name]


def base_version(cwd, target_sha, tag_version):
    if tag_version:
        return tag_version
    match = PUBSPEC_VERSION.search(git(cwd, "show", f"{target_sha}:apps/mobile/pubspec.yaml"))
    if not match:
        raise CollectError("Could not read a numeric version from apps/mobile/pubspec.yaml.")
    return tuple(int(part) for part in match.groups())


def next_versions(major, minor, patch):
    return {"patch": f"{major}.{minor}.{patch + 1}", "minor": f"{major}.{minor + 1}.0", "major": f"{major + 1}.0.0"}


def added_proposals(cwd, start, end):
    if start:
        names = git(cwd, "diff", "--name-only", "--diff-filter=A", start, end, "--", ARCHIVE_GLOB).split("\n")
    else:
        names = git(cwd, "ls-tree", "-r", "--name-only", end, "--", "openspec/changes/archive").split("\n")
    return sorted(name for name in names if PROPOSAL.fullmatch(name))


def section(text, title):
    match = re.search(rf"(?ms)^## {re.escape(title)}[ \t]*\n(.*?)(?=^## |\Z)", text)
    return match.group(1).strip() if match else ""


def describe_change(cwd, target_sha, proposal_path):
    archive = proposal_path.rsplit("/", 1)[0]
    text = git(cwd, "show", f"{target_sha}:{proposal_path}")
    has_specs = git(cwd, "ls-tree", "--name-only", target_sha, "--", f"{archive}/specs").strip()
    listing = git(cwd, "ls-tree", "-d", "--name-only", f"{target_sha}:{archive}/specs").split() if has_specs else []
    folder = archive.rsplit("/", 1)[1]
    return {
        "name": DATE_PREFIX.sub("", folder, count=1),
        "archivePath": archive,
        "capabilities": sorted(listing),
        "why": section(text, "Why"),
        "whatChanges": section(text, "What Changes"),
    }


def merged_pulls(request, repo):
    pulls = paginate(request, f"repos/{repo}/pulls?state=closed&base=main")
    return [p for p in pulls if p.get("merged_at") and p.get("merge_commit_sha")]


def pulls_without_change(cwd, request, repo, start, target_sha):
    revision = f"{start}..{target_sha}" if start else target_sha
    first_parent = set(git(cwd, "rev-list", "--first-parent", revision).split())
    result = []
    for pull in merged_pulls(request, repo):
        sha = pull["merge_commit_sha"]
        if sha not in first_parent:
            continue
        parents = git(cwd, "rev-list", "--parents", "-n", "1", sha).split()[1:]
        if not added_proposals(cwd, parents[0] if parents else None, sha):
            result.append({NUMBER: pull[NUMBER], TITLE: pull[TITLE], "url": pull[HTML_URL]})
    return sorted(result, key=lambda item: item[NUMBER])


def paginate(request, endpoint, items=None):
    """Read all pages of a list endpoint; items extracts the list from a search response."""
    separator = "&" if "?" in endpoint else "?"
    page = 1
    while True:
        data = request("GET", f"{endpoint}{separator}per_page={PAGE_SIZE}&page={page}")
        batch = items(data) if items else data
        if not isinstance(batch, list):
            raise CollectError(f"Could not read {endpoint.split('?', 1)[0]}.")
        yield from (entry for entry in batch if isinstance(entry, dict))
        if len(batch) < PAGE_SIZE:
            return
        page += 1


def search_items(data):
    if isinstance(data, dict) and data.get("incomplete_results"):
        raise CollectError("GitHub returned incomplete search results; retry later.")
    return data.get("items") if isinstance(data, dict) else None


def last_evidence(comments):
    """The trusted comment and offset of the last unquoted 'Nachweis nach Merge' line, or (None, None)."""
    found: tuple[dict | None, int | None] = (None, None)
    for item in comments:
        if item.get("author_association") not in TRUSTED_AUTHORS:
            continue
        body = item.get("body")
        for match in EVIDENCE_LINE.finditer(body if isinstance(body, str) else ""):
            found = (item, match.start())
    return found


def is_ancestor(cwd, sha, target_sha):
    result = subprocess.run(
        ["git", "merge-base", "--is-ancestor", sha, target_sha],
        cwd=cwd,
        capture_output=True,
        text=True,
        timeout=120,
        check=False,
    )
    if result.returncode not in (0, 1):
        raise CollectError(f"git merge-base failed: {result.stderr.strip()[:500]}")
    return result.returncode == 0


def pending_entry(cwd, found_issue, item, offset, target_sha):
    details = item["body"][offset:]
    match = PENDING_LINE.match(details)
    if not match or not SHA.fullmatch(match.group(1)):
        return None
    known = commit_sha(cwd, match.group(1))
    return {
        "issue": found_issue[NUMBER],
        TITLE: found_issue.get(TITLE, ""),
        "url": found_issue.get(HTML_URL, ""),
        "commentUrl": item.get(HTML_URL, ""),
        "mergeSha": match.group(1),
        "inTarget": bool(known) and is_ancestor(cwd, known, target_sha),
        "knownCommit": known is not None,
        "details": details[:DETAILS_LIMIT],
    }


def pending_verifications(cwd, request, repo, target_sha):
    """Open post-merge verifications of any issue; the search is fuzzy, the line check decides."""
    query = quote(f"repo:{repo} is:issue {EVIDENCE_SEARCH}", safe="")
    result = []
    for found_issue in paginate(request, f"search/issues?q={query}", search_items):
        number = found_issue.get(NUMBER)
        if not isinstance(number, int):
            raise CollectError("Could not read the issue search result.")
        item, offset = last_evidence(paginate(request, f"repos/{repo}/issues/{number}/comments"))
        entry = pending_entry(cwd, found_issue, item, offset, target_sha) if item else None
        if entry:
            result.append(entry)
    return sorted(result, key=lambda entry: entry["issue"])


def collect(cwd, target, repo, request):
    target_sha = resolve_commit(cwd, target)
    tag, tag_version = last_tag(cwd, target_sha)
    tag_sha = git(cwd, "rev-list", "-n", "1", tag).strip() if tag else None
    commits = int(git(cwd, "rev-list", "--count", f"{tag}..{target_sha}" if tag else target_sha).strip())
    empty = commits == 0 or tag_sha == target_sha
    changes = [] if empty else [describe_change(cwd, target_sha, p) for p in added_proposals(cwd, tag, target_sha)]
    repo = None if empty else resolve_repo(cwd, repo)
    pulls = [] if empty else pulls_without_change(cwd, request, repo, tag, target_sha)
    pending = [] if empty else pending_verifications(cwd, request, repo, target_sha)
    return {
        "lastTag": tag,
        "lastTagSha": tag_sha,
        "targetSha": target_sha,
        "nextVersions": next_versions(*base_version(cwd, target_sha, tag_version)),
        "changes": changes,
        "pullRequests": pulls,
        "pendingVerifications": pending,
        "empty": empty,
    }


def main(argv=None, request=github_api.request, cwd=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", default="origin/main")
    parser.add_argument("--repo", default="")
    args = parser.parse_args(argv)
    if args.target.startswith("-"):
        print("error: --target must be a ref, not an option", file=sys.stderr)
        return 2
    try:
        data = collect(cwd, args.target, args.repo, request)
    except (CollectError, OSError, ValueError, subprocess.SubprocessError) as error:
        print(f"error: {github_api.diagnostic(error)}", file=sys.stderr)
        return 1
    json.dump(data, sys.stdout, ensure_ascii=False, indent=2)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
