"""Shared, shell-free GitHub CLI transport for repository automation."""
import json
import re
import subprocess


def request(method, endpoint, payload=None):
    if method not in {"GET", "POST", "PATCH", "PUT", "DELETE"}:
        raise ValueError("Unsupported GitHub API method")
    if not re.fullmatch(r"[A-Za-z][A-Za-z\d_./?=&%+:-]*", endpoint, re.ASCII) or "://" in endpoint:
        raise ValueError("Use a relative GitHub API endpoint, not a URL or option")
    args = ["gh", "api", "--method", method, endpoint]
    if payload is not None:
        args.extend(["--input", "-"])
    response = subprocess.run(args, input=json.dumps(payload) if payload is not None else None,
                              check=True, capture_output=True, text=True, timeout=60)
    data = json.loads(response.stdout) if response.stdout.strip() else None
    if isinstance(data, dict) and data.get("errors"):
        raise ValueError("GitHub GraphQL request failed")
    return data


def graphql(query, variables):
    return request("POST", "graphql", {"query": query, "variables": variables})["data"]
