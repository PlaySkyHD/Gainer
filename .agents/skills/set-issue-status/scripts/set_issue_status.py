#!/usr/bin/env python3
"""Set one issue's native GitHub status by name and verify it by an independent re-read."""

import argparse
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_api import graphql

QUERY = """query($owner:String!,$repo:String!,$number:Int!,$after:String) {
  viewer { login }
  repository(owner:$owner,name:$repo) {
    issue(number:$number) {
      id state status { id name }
      assignees(first:100) { nodes { login } pageInfo { hasNextPage } }
      closedByPullRequestsReferences(first:20,includeClosedPrs:true) {
        nodes { number state } pageInfo { hasNextPage }
      }
    }
    planningStatuses(first:100,after:$after) {
      nodes { id name category { key state } }
      pageInfo { hasNextPage endCursor }
    }
  }
}"""
MUTATION = """mutation($issue:ID!,$status:ID!) {
  setIssueStatus(input:{issueId:$issue,statusId:$status}) { clientMutationId }
}"""
STARTED, EARLY, COMPLETED = "started", {"backlog", "planned"}, "completed"


class Blocked(Exception):
    """A guard refuses the transition; the caller decides, nothing was written."""


def read_snapshot(repo, number):
    owner, name = repo.split("/")
    after, statuses, cursors = None, [], set()
    while True:
        data = graphql(QUERY, {"owner": owner, "repo": name, "number": number, "after": after})
        issue = (data.get("repository") or {}).get("issue")
        if not issue:
            raise ValueError(f"Issue {repo}#{number} not found")
        connection = data["repository"]["planningStatuses"]
        statuses.extend(connection["nodes"])
        page = connection["pageInfo"]
        if not page["hasNextPage"]:
            break
        if not page["endCursor"] or page["endCursor"] in cursors:
            raise ValueError("Planning status pagination did not advance")
        cursors.add(page["endCursor"])
        after = page["endCursor"]
    if issue["assignees"]["pageInfo"]["hasNextPage"]:
        raise ValueError("Too many assignees to verify ownership")
    return {"viewer": data["viewer"]["login"], "issue": issue, "statuses": statuses}


def resolve_status(statuses, name):
    matches = [s for s in statuses if s["name"] == name]
    if len(matches) != 1:
        available = ", ".join(sorted({s["name"] for s in statuses}))
        kind = "ambiguous" if matches else "unknown"
        raise ValueError(f"Status {name!r} is {kind}; available: {available}")
    return matches[0]


def category_of(statuses, status):
    if not status:
        return None
    return next((s["category"]["key"] for s in statuses if s["id"] == status["id"]), None)


def check_owner(snapshot):
    viewer = snapshot["viewer"]
    foreign = sorted(a["login"] for a in snapshot["issue"]["assignees"]["nodes"] if a["login"] != viewer)
    if foreign:
        raise Blocked(f"blocked-owned: assigned to {', '.join(foreign)}")


def check_merged(issue, target, allow_unmerged):
    if target["category"]["key"] != COMPLETED or allow_unmerged:
        return
    linked = issue["closedByPullRequestsReferences"]
    prs = linked["nodes"]
    if any(pr["state"] == "MERGED" for pr in prs):
        return
    if linked["pageInfo"]["hasNextPage"]:
        raise ValueError("Too many linked pull requests to verify merge state")
    unmerged = [pr["number"] for pr in prs if pr["state"] == "OPEN"]
    if unmerged:
        raise Blocked(f"blocked-status: linked PR #{unmerged[0]} is not merged; merge first or pass --allow-unmerged")


def check_transition(snapshot, target, allow_reopen, allow_downgrade, allow_unmerged=False):
    issue = snapshot["issue"]
    if issue["state"] == "CLOSED" and target["category"]["state"] == "OPEN" and not allow_reopen:
        raise Blocked(f"blocked-status: {target['name']!r} would reopen the closed issue; pass --allow-reopen")
    current = category_of(snapshot["statuses"], issue["status"])
    if current == STARTED and target["category"]["key"] in EARLY and not allow_downgrade:
        raise Blocked(f"blocked-status: downgrading started work to {target['name']!r}; pass --allow-downgrade")
    check_merged(issue, target, allow_unmerged)


def view(issue):
    return {"state": issue["state"], "status": (issue["status"] or {}).get("name")}


def set_issue_status(
    repo, number, name, dry_run=False, allow_reopen=False, allow_downgrade=False, allow_unmerged=False
):
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repo, re.ASCII) or number < 1:
        raise ValueError("Expected --repo owner/name and a positive --issue number")
    before = read_snapshot(repo, number)
    target = resolve_status(before["statuses"], name)
    report = {
        "repository": repo,
        "issue": number,
        "viewer": before["viewer"],
        "target": name,
        "statusId": target["id"],
        "before": view(before["issue"]),
    }
    expected = {"state": target["category"]["state"], "status": name}
    check_owner(before)
    if (before["issue"]["status"] or {}).get("id") == target["id"]:
        if report["before"] != expected:
            raise ValueError(f"Status matches but state differs: {json.dumps(report, ensure_ascii=False)}")
        return {**report, "result": "unchanged", "after": report["before"]}
    check_transition(before, target, allow_reopen, allow_downgrade, allow_unmerged)
    if dry_run:
        return {**report, "result": "dry-run", "after": None}
    graphql(MUTATION, {"issue": before["issue"]["id"], "status": target["id"]})
    after = view(read_snapshot(repo, number)["issue"])
    report.update(result="updated", after=after)
    if after != expected:
        raise ValueError(f"Verification failed: {json.dumps(report, ensure_ascii=False)}")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True)
    parser.add_argument("--issue", required=True, type=int)
    parser.add_argument("--status", required=True, help="exact planning status name, e.g. 'In progress'")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--allow-reopen", action="store_true", help="explicitly authorised reopen of a closed issue")
    parser.add_argument("--allow-downgrade", action="store_true", help="explicitly authorised started -> Backlog/Todo")
    parser.add_argument(
        "--allow-unmerged",
        action="store_true",
        help="explicitly authorised Done while a linked PR is open and none is merged",
    )
    args = parser.parse_args()
    try:
        result = set_issue_status(
            args.repo,
            args.issue,
            args.status,
            args.dry_run,
            args.allow_reopen,
            args.allow_downgrade,
            args.allow_unmerged,
        )
    except Blocked as error:
        print(json.dumps({"result": "blocked", "reason": str(error)}, ensure_ascii=False))
        return 2
    except (ValueError, KeyError, TypeError, OSError) as error:
        print(f"Status update failed: {error}", file=sys.stderr)
        return 1
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
