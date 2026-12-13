#!/usr/bin/env python3
"""Read one GitHub issue and every comment page through gh REST; no mutations."""

import argparse
import json
import re
import subprocess
import sys


def gh_json(*args):
    result = subprocess.run(["gh", *args], check=True, capture_output=True, text=True)
    if "--paginate" in args:
        # gh 2.46 has no --slurp; --paginate emits consecutive JSON documents.
        decoder = json.JSONDecoder()
        remaining = result.stdout.lstrip()
        pages = []
        while remaining:
            page, end = decoder.raw_decode(remaining)
            if not isinstance(page, list):
                raise ValueError("Expected paginated comment arrays")
            pages.append(page)
            remaining = remaining[end:].lstrip()
        if not pages:
            raise ValueError("Missing comment page")
        return pages
    return json.loads(result.stdout)


def resolve_issue(value, repo):
    match = re.fullmatch(r"https://github\.com/([\w.-]+/[\w.-]+)/issues/([1-9]\d*)/?", value, re.ASCII)
    if match:
        if repo and repo.lower() != match[1].lower():
            raise ValueError("Issue URL and --repo disagree")
        return match[1], int(match[2])
    if not re.fullmatch(r"[1-9]\d*", value, re.ASCII):
        raise ValueError("Expected a positive issue number or a github.com issue URL")
    repo = repo or gh_json("repo", "view", "--json", "nameWithOwner")["nameWithOwner"]
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repo):
        raise ValueError("Expected --repo owner/name")
    return repo, int(value)


def read_issue(value, repo=None):
    repository, number = resolve_issue(value, repo)
    endpoint = f"repos/{repository}/issues/{number}"
    issue = gh_json("api", endpoint)
    if "pull_request" in issue:
        raise ValueError("This number identifies a pull request, not an issue")
    pages = gh_json("api", "--paginate", endpoint + "/comments?per_page=100")
    return {
        "repository": repository,
        "number": issue["number"],
        "url": issue["html_url"],
        "title": issue["title"],
        "body": issue.get("body") or "",
        "state": issue["state"],
        "createdAt": issue["created_at"],
        "updatedAt": issue["updated_at"],
        "status": issue.get("status"),
        "labels": [label["name"] for label in issue.get("labels", [])],
        "assignees": [user["login"] for user in issue.get("assignees", [])],
        "comments": [
            {
                "url": c["html_url"],
                "author": (c.get("user") or {}).get("login"),
                "body": c.get("body") or "",
                "updatedAt": c["updated_at"],
            }
            for page in pages
            for c in page
        ],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("issue")
    parser.add_argument("--repo")
    args = parser.parse_args()
    try:
        print(json.dumps(read_issue(args.issue, args.repo), ensure_ascii=False, indent=2))
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        print(f"Issue read failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
