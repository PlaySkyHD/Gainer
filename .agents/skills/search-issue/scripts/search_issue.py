#!/usr/bin/env python3
"""Read-only multi-query issue search, with explicit pagination and search limits."""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import urlencode

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_api import request


def build_query(repo, query, state, labels):
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repo, re.ASCII):
        raise ValueError("Expected repository owner/name")
    if state not in {"all", "open", "closed"}:
        raise ValueError("Expected state all, open or closed")
    if not query.strip() or re.search(r"(?<![\w:])-?(?:repo|org|user|is|type|state|label):", query, re.IGNORECASE):
        raise ValueError("Use search terms; scope, state and labels belong in the explicit options")
    terms = [f"repo:{repo}", "is:issue", query]
    if state != "all":
        terms.append(f"is:{state}")
    for label in labels:
        if not label or any(c in label for c in '"\\\r\n'):
            raise ValueError("Label must be nonempty and cannot contain quotes, backslashes or newlines")
        terms.append(f'label:"{label}"')
    return " ".join(terms)


def verify_page(data, previous_total):
    if data["incomplete_results"]:
        raise ValueError("GitHub search is incomplete; narrow the query and retry")
    count = data["total_count"]
    if type(count) is not int or count < 0 or not isinstance(data["items"], list):
        raise ValueError("Invalid GitHub search response")
    if previous_total is not None and count != previous_total:
        raise ValueError("Search results changed during pagination; retry")
    return count, data["items"]


def search_variant(repo, query, state, labels, limit):
    scoped = build_query(repo, query, state, labels)
    page = 1
    found: list[dict] = []
    fetched = 0
    total = None
    while True:
        params = urlencode({"q": scoped, "per_page": min(100, limit), "page": page})
        data = request("GET", "search/issues?" + params)
        total, batch = verify_page(data, total)
        if not batch and fetched < min(total, limit, 1000):
            raise ValueError("Search pagination ended before the reported total")
        batch = batch[: limit - fetched]
        fetched += len(batch)
        found.extend(
            item
            for item in batch
            if "pull_request" not in item
            and item["repository_url"].casefold() == f"https://api.github.com/repos/{repo}".casefold()
        )
        if fetched >= min(total, limit, 1000):
            return found, {"query": query, "total": total, "fetched": fetched, "complete": fetched >= total}
        page += 1


def search(repo, queries, state="all", labels=(), limit=100):
    if not 1 <= limit <= 1000 or not 1 <= len(queries) <= 10:
        raise ValueError("Use 1–10 queries and a per-query limit from 1 to 1000")
    issues = {}
    summaries = []
    for query in dict.fromkeys(queries):
        matches, summary = search_variant(repo, query, state, labels, limit)
        summaries.append(summary)
        for item in matches:
            key = item["number"]
            if key not in issues:
                issues[key] = {
                    "number": key,
                    "url": item["html_url"],
                    "title": item["title"],
                    "body": item.get("body") or "",
                    "state": item["state"],
                    "updatedAt": item["updated_at"],
                    "labels": [label["name"] for label in item.get("labels", [])],
                    "matchedQueries": [],
                }
            issues[key]["matchedQueries"].append(query)
    return {
        "repository": repo,
        "state": state,
        "labels": list(labels),
        "limitPerQuery": limit,
        "complete": all(s["complete"] for s in summaries),
        "searches": summaries,
        "issues": list(issues.values()),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True)
    parser.add_argument("--query", action="append", required=True)
    parser.add_argument("--state", choices=["all", "open", "closed"], default="all")
    parser.add_argument("--label", action="append", default=[])
    parser.add_argument("--limit", type=int, default=100)
    args = parser.parse_args()
    try:
        print(
            json.dumps(search(args.repo, args.query, args.state, args.label, args.limit), ensure_ascii=False, indent=2)
        )
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print(f"Issue search failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
