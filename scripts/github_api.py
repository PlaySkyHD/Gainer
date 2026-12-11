"""Shared, shell-free GitHub CLI transport for repository automation."""

import json
import os
import re
import subprocess


def diagnostic(message):
    text = str(message)
    for key in ("GH_TOKEN", "GITHUB_TOKEN"):
        token = os.environ.get(key)
        if token:
            text = text.replace(token, "[REDACTED]")
    return text[:2000]


def request(method, endpoint, payload=None):
    if method not in {"GET", "POST", "PATCH", "PUT", "DELETE"}:
        raise ValueError("Unsupported GitHub API method")
    if not re.fullmatch(r"[A-Za-z][A-Za-z\d_./?=&%+:~-]*", endpoint, re.ASCII) or "://" in endpoint:
        raise ValueError("Use a relative GitHub API endpoint, not a URL or option")
    args = ["gh", "api", "--method", method, endpoint]
    if payload is not None:
        args.extend(["--input", "-"])
    try:
        response = subprocess.run(
            args,
            input=json.dumps(payload) if payload is not None else None,
            check=True,
            capture_output=True,
            text=True,
            timeout=60,
        )
    except subprocess.CalledProcessError as error:
        detail = diagnostic(error.stderr or f"gh exited with status {error.returncode}")
        raise OSError(f"GitHub API {method} {endpoint.split('?', 1)[0]} failed: {detail}") from error
    data = json.loads(response.stdout) if response.stdout.strip() else None
    if isinstance(data, dict) and data.get("errors"):
        errors = data["errors"]
        messages = (
            [e["message"] for e in errors if isinstance(e, dict) and isinstance(e.get("message"), str)]
            if isinstance(errors, list)
            else []
        )
        detail = diagnostic("; ".join(messages) or "No error message returned")
        raise ValueError(f"GitHub GraphQL request failed: {detail}")
    return data


def graphql(query, variables):
    return request("POST", "graphql", {"query": query, "variables": variables})["data"]
