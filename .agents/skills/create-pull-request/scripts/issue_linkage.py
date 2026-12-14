#!/usr/bin/env python3
"""Manually link issues through gh api and verify/publish PR linkage checks."""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_api import request as api

QUERY = """query($owner:String!,$repo:String!,$number:Int!,$after:String,$userLinkedOnly:Boolean!) {
  repository(owner:$owner,name:$repo) { pullRequest(number:$number) {
    closingIssuesReferences(first:100,after:$after,userLinkedOnly:$userLinkedOnly) {
      nodes { number url repository { nameWithOwner } }
      pageInfo { hasNextPage endCursor }
    }
  } }
}"""
MUTATION = """mutation($issue:ID!,$prs:[ID!]!) {
  addCloseIssueReferences(input:{issueId:$issue,pullRequestIds:$prs}) { issue { id } }
}"""


def validate_target(repo, number):
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repo, re.ASCII) or number < 1:
        raise ValueError("Expected owner/repository and a positive PR number")


def manual_links(repo, number):
    return closing_links(repo, number, user_linked_only=True)


def closing_links(repo, number, user_linked_only=False):
    owner, name = repo.split("/")
    after = None
    links: list[dict] = []
    while True:
        result = api(
            "POST",
            "graphql",
            {
                "query": QUERY,
                "variables": {
                    "owner": owner,
                    "repo": name,
                    "number": number,
                    "after": after,
                    "userLinkedOnly": user_linked_only,
                },
            },
        )
        connection = result["data"]["repository"]["pullRequest"]["closingIssuesReferences"]
        links.extend(n for n in connection["nodes"] if n["repository"]["nameWithOwner"].casefold() == repo.casefold())
        page = connection["pageInfo"]
        if not page["hasNextPage"]:
            return links
        cursor = page["endCursor"]
        if not cursor or cursor == after:
            raise ValueError("GitHub returned invalid issue pagination")
        after = cursor


def link(repo, number, issue_number):
    validate_target(repo, number)
    if issue_number < 1:
        raise ValueError("Expected a positive issue number")
    pr = api("GET", f"repos/{repo}/pulls/{number}")
    issue = api("GET", f"repos/{repo}/issues/{issue_number}")
    if pr["state"] != "open" or issue["state"] != "open" or "pull_request" in issue:
        raise ValueError("Link an open PR to an open issue, not another PR")
    if not any(n["number"] == issue_number for n in manual_links(repo, number)):
        api("POST", "graphql", {"query": MUTATION, "variables": {"issue": issue["node_id"], "prs": [pr["node_id"]]}})
    links = manual_links(repo, number)
    if not any(n["number"] == issue_number for n in links):
        message = "Manual Development linkage was not verified"
        if any(n["number"] == issue_number for n in closing_links(repo, number)):
            message += (
                f": PR body closes #{issue_number} by keyword; "
                f"replace it with `Issue: #{issue_number}` and run link again"
            )
        raise ValueError(message)
    return {"repository": repo, "pr": number, "issue": issue_number, "manualLinkVerified": True, "issues": links}


def dependabot_pr(pr, repo):
    return (
        pr["user"]["login"] == "dependabot[bot]"
        and pr["user"]["type"] == "Bot"
        and (pr["head"].get("repo") or {}).get("full_name", "").casefold() == repo.casefold()
    )


def check(repo, number, publish=False):
    validate_target(repo, number)
    pr = api("GET", f"repos/{repo}/pulls/{number}")
    head = pr["head"]["sha"]
    try:
        result = evaluate(repo, number, pr)
        if api("GET", f"repos/{repo}/pulls/{number}")["head"]["sha"] != head:
            raise ValueError("PR head changed; run Issue linkage again")
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
        report_failure(repo, head, publish)
        raise
    if publish:
        finish(repo, head, result["ok"], result["message"])
    return dict(result, head=head)


def evaluate(repo, number, pr):
    if pr["state"] != "open":
        raise ValueError("Expected an open pull request")
    if dependabot_pr(pr, repo):
        return {"ok": True, "issues": [], "message": "Verified same-repository Dependabot PR: issue exemption."}
    links = manual_links(repo, number)
    return {
        "ok": bool(links),
        "issues": links,
        "message": "Manual Development issue linkage verified: " + ", ".join(n["url"] for n in links)
        if links
        else "No manually linked issue in this repository. Run issue_linkage.py link --repo OWNER/REPO --pr N --issue N.",
    }


def report_failure(repo, head, publish):
    if not publish:
        return
    try:
        finish(repo, head, False, "Issue linkage could not be verified; inspect the workflow failure.")
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print(f"Publishing the failed check also failed: {error}", file=sys.stderr)


def finish(repo, head, ok, message):
    # Create only final check runs: cancellation cannot orphan an in-progress run.
    api(
        "POST",
        f"repos/{repo}/check-runs",
        {
            "name": "Issue linkage",
            "head_sha": head,
            "status": "completed",
            "conclusion": "success" if ok else "failure",
            "output": {"title": "Issue linkage", "summary": message},
        },
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["link", "check"])
    parser.add_argument("--repo", required=True)
    parser.add_argument("--pr", required=True, type=int)
    parser.add_argument("--issue", type=int)
    parser.add_argument("--publish", action="store_true", help="Publish a check on the current PR head")
    args = parser.parse_args()
    try:
        if args.action == "link":
            if args.issue is None or args.publish:
                raise ValueError("link requires --issue; --publish belongs to check")
            result = link(args.repo, args.pr, args.issue)
        else:
            result = check(args.repo, args.pr, args.publish)
        print(json.dumps(result, ensure_ascii=False))
        return 0 if result.get("ok", True) else 1
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print(f"Issue linkage failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
