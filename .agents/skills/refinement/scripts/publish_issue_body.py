#!/usr/bin/env python3
"""Publish a refined issue body: refuse on foreign body changes, PATCH, then verify by an independent re-read."""
import argparse
import difflib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_api import request


class Conflict(Exception):
    """The current body differs from the base body; nothing was written."""


class Mismatch(Exception):
    """The body read back after the write differs from the draft."""


def safe_path(path):
    """Only read files below the working directory or the system temp directory (Sonar S8707)."""
    resolved = os.path.realpath(path)
    bases = list(dict.fromkeys([os.path.realpath(os.getcwd()), os.path.realpath(tempfile.gettempdir())]))
    for base in bases:
        if resolved == base or resolved.startswith(base + os.sep):
            return resolved
    raise ValueError(f"path {path!r} is outside the working and temp directories (allowed: {', '.join(bases)})")


def read_text(path):
    with open(safe_path(path), encoding="utf-8") as handle:
        return handle.read()


def same(left, right):
    return left.rstrip() == right.rstrip()


def read_issue(endpoint):
    issue = request("GET", endpoint)
    return issue.get("body") or "", issue.get("updated_at")


def conflict_diff(base, current):
    lines = difflib.unified_diff(base.rstrip().splitlines(), current.rstrip().splitlines(),
                                 "base-body", "current-body", lineterm="")
    return "\n".join(lines)


def outcome(report, result, updated_after):
    return {**report, "result": result, "updatedAtAfter": updated_after}


def publish_issue_body(repo, number, body, base, dry_run=False):
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repo, re.ASCII) or number < 1:
        raise ValueError("Expected --repo owner/name and a positive --issue number")
    endpoint = f"repos/{repo}/issues/{number}"
    current, updated_before = read_issue(endpoint)
    report = {"repository": repo, "issue": number, "updatedAtBefore": updated_before}
    if same(current, body):
        return outcome(report, "unchanged", updated_before)
    if not same(current, base):
        raise Conflict(json.dumps(outcome(report, "conflict", updated_before)), conflict_diff(base, current))
    if dry_run:
        return outcome(report, "dry-run", updated_before)
    request("PATCH", endpoint, {"body": body})
    stored, updated_after = read_issue(endpoint)
    if not same(stored, body):
        raise Mismatch(json.dumps(outcome(report, "mismatch", updated_after)))
    return outcome(report, "updated", updated_after)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True)
    parser.add_argument("--issue", required=True, type=int)
    parser.add_argument("--body-file", required=True, help="refined body to publish (below cwd or temp dir)")
    parser.add_argument("--base-body-file", required=True, help="body the draft is based on (last read)")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    try:
        body = read_text(args.body_file)
        base = read_text(args.base_body_file)
        result = publish_issue_body(args.repo, args.issue, body, base, args.dry_run)
    except Conflict as error:
        report, diff = error.args
        print(report)
        print(diff, file=sys.stderr)
        return 2
    except Mismatch as error:
        print(error.args[0])
        return 1
    except (ValueError, KeyError, TypeError, AttributeError, OSError, subprocess.SubprocessError) as error:
        print(f"Publishing the issue body failed: {error}", file=sys.stderr)
        return 1
    print(json.dumps(result, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
