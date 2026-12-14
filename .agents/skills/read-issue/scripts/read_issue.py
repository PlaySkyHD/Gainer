#!/usr/bin/env python3
"""Read GitHub issues and every comment page through gh REST as JSON or text; no mutations."""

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
                "createdAt": c["created_at"],
                "updatedAt": c["updated_at"],
            }
            for page in pages
            for c in page
        ],
    }


def joined(values):
    return ",".join(values) or "-"


def format_text(issue):
    status = issue["status"]["name"] if issue["status"] else "null"
    lines = [
        f"#{issue['number']} {issue['title']} | state={issue['state']} | status={status}"
        f" | assignees={joined(issue['assignees'])} | labels={joined(issue['labels'])}"
        f" | created={issue['createdAt']} | updated={issue['updatedAt']}",
        issue["url"],
        "",
        issue["body"],
    ]
    for comment in issue["comments"]:
        lines += [f"--- Kommentar {comment['author']} {comment['createdAt']} {comment['url']}", comment["body"]]
    return "\n".join(lines)


def render(issues, output_format):
    if output_format == "text":
        return "\n====\n".join(format_text(issue) for issue in issues)
    return json.dumps(issues[0] if len(issues) == 1 else issues, ensure_ascii=False, indent=2)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("issue", nargs="+", help="issue number or github.com issue URL")
    parser.add_argument("--repo")
    parser.add_argument("--format", choices=["json", "text"], default="json", help="json (default) or readable text")
    args = parser.parse_args(argv)
    issues = []
    for value in args.issue:
        try:
            issues.append(read_issue(value, args.repo))
        except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
            print(f"Issue read failed: {value}: {error}", file=sys.stderr)
            return 1
    print(render(issues, args.format))
    return 0


if __name__ == "__main__":
    sys.exit(main())
