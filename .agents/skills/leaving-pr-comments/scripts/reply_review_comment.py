#!/usr/bin/env python3
"""Reply to an inline review comment and resolve only the thread that contains that comment."""

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_api import diagnostic, graphql, request

REPO = re.compile(r"[A-Za-z\d][A-Za-z\d-]{0,38}/[A-Za-z\d._-]{1,100}", re.ASCII)

THREADS_QUERY = """
query($owner: String!, $name: String!, $number: Int!, $after: String) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $number) {
      reviewThreads(first: 100, after: $after) {
        nodes { id isResolved comments(first: 100) { nodes { databaseId } } }
        pageInfo { hasNextPage endCursor }
      }
    }
  }
}
"""

RESOLVE_MUTATION = """
mutation($thread: ID!) {
  resolveReviewThread(input: {threadId: $thread}) { thread { id isResolved } }
}
"""


class ThreadError(Exception):
    """No single thread could be resolved for the answered comment."""


def safe_path(path):
    """Only read files below the working directory or the system temp directory (Sonar S8707)."""
    resolved = os.path.realpath(path)
    bases = list(dict.fromkeys([os.path.realpath(os.getcwd()), os.path.realpath(tempfile.gettempdir())]))
    for base in bases:
        if resolved == base or resolved.startswith(base + os.sep):
            return resolved
    raise ValueError(f"path {path!r} is outside the working and temp directories (allowed: {', '.join(bases)})")


def positive(value):
    if not re.fullmatch(r"[1-9]\d{0,19}", value, re.ASCII):
        raise argparse.ArgumentTypeError(f"expected a positive integer, got {value!r}")
    return int(value)


def repository(value):
    if not REPO.fullmatch(value) or ".." in value:
        raise argparse.ArgumentTypeError(f"expected <owner>/<repo>, got {value!r}")
    return value


class Parser(argparse.ArgumentParser):
    """Raise on invalid arguments instead of exiting, so main reports them with exit 1."""

    def error(self, message):
        raise ValueError(message)


def parse_args(argv):
    parser = Parser(description=__doc__)
    parser.add_argument("--repo", required=True, type=repository)
    parser.add_argument("--pr", required=True, type=positive)
    parser.add_argument("--comment-id", required=True, type=positive, help="databaseId of the top-level comment")
    parser.add_argument("--body-file", required=True)
    parser.add_argument("--resolve", action="store_true", help="resolve the thread containing the comment")
    return parser.parse_args(argv)


def read_body(path):
    with open(safe_path(path), encoding="utf-8") as handle:
        body = handle.read()
    if not body.strip():
        raise ValueError("body file is empty")
    return body


def find_thread(repo, pr, comment_id):
    owner, name = repo.split("/", 1)
    matches, after = [], None
    while True:
        variables = {"owner": owner, "name": name, "number": pr, "after": after}
        threads = graphql(THREADS_QUERY, variables)["repository"]["pullRequest"]["reviewThreads"]
        for node in threads["nodes"]:
            if any(c.get("databaseId") == comment_id for c in node["comments"]["nodes"]):
                matches.append(node)
        if not threads["pageInfo"]["hasNextPage"]:
            break
        after = threads["pageInfo"]["endCursor"]
    if len(matches) != 1:
        raise ThreadError(f"expected exactly one review thread containing comment {comment_id}, found {len(matches)}")
    return matches[0]


def resolve(thread):
    if thread["isResolved"]:
        return True
    result = graphql(RESOLVE_MUTATION, {"thread": thread["id"]})["resolveReviewThread"]["thread"]
    return bool(result and result.get("isResolved"))


def unknown_reply(reason):
    """The POST may have reached GitHub; a retry without checking the thread could post the reply twice."""
    print(
        f"error: reply status unknown ({reason}), check the thread before retrying; nothing resolved", file=sys.stderr
    )
    return 1


def main(argv=None):
    try:
        args = parse_args(argv)
        body = read_body(args.body_file)
    except (OSError, ValueError) as error:
        print(f"error: {diagnostic(error)}", file=sys.stderr)
        return 1
    endpoint = f"repos/{args.repo}/pulls/{args.pr}/comments/{args.comment_id}/replies"
    try:
        reply = request("POST", endpoint, {"body": body})
    except (subprocess.TimeoutExpired, json.JSONDecodeError) as error:
        return unknown_reply(type(error).__name__)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(f"error: reply was not posted, nothing resolved: {diagnostic(error)}", file=sys.stderr)
        return 1
    if not isinstance(reply, dict) or not reply.get("html_url"):
        return unknown_reply("no html_url in the response")
    result = {"reply_url": reply["html_url"], "thread_id": None, "resolved": False}
    code = 0
    if args.resolve:
        try:
            thread = find_thread(args.repo, args.pr, args.comment_id)
            result["thread_id"] = thread["id"]
            resolved = resolve(thread)
            result["resolved"] = resolved
            if not resolved:
                print(f"error: resolving thread {thread['id']} was not confirmed", file=sys.stderr)
                code = 1
        except (OSError, ValueError, KeyError, TypeError, ThreadError, subprocess.SubprocessError) as error:
            print(f"error: reply posted, thread not resolved: {diagnostic(error)}", file=sys.stderr)
            code = 1
    print(json.dumps(result))
    return code


if __name__ == "__main__":
    sys.exit(main())
