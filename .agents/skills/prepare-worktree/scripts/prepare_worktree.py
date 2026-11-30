#!/usr/bin/env python3
"""Fetch origin/main and create a fresh worktree on its exact SHA."""
import argparse
import json
from pathlib import Path
import subprocess
import sys


def git(repo, *args):
    return subprocess.run(["git", "-C", str(repo), *args], check=True,
                          capture_output=True, text=True).stdout.strip()


def prepare_worktree(repo, branch, path):
    repo = Path(git(repo, "rev-parse", "--show-toplevel"))
    target = Path(path).expanduser()
    if not target.is_absolute():
        raise ValueError("Worktree path must be absolute")
    target = target.resolve()
    if target.exists():
        raise ValueError("Worktree target already exists; inspect it for resumption")
    if branch in {"main", "master"} or branch.startswith("-"):
        raise ValueError("Use a new feature branch")
    git(repo, "check-ref-format", "--branch", branch)
    exists = subprocess.run(["git", "-C", str(repo), "show-ref", "--verify", "--quiet",
                             f"refs/heads/{branch}"])
    if exists.returncode != 1:
        raise ValueError("Branch already exists or could not be inspected")
    # No local main checkout, stale fallback, forced fetch or user-change cleanup.
    git(repo, "fetch", "origin", "refs/heads/main:refs/remotes/origin/main")
    base = git(repo, "rev-parse", "--verify", "refs/remotes/origin/main^{commit}")
    git(repo, "worktree", "add", "-b", branch, str(target), base)
    return {"worktree": str(target), "branch": branch, "baseSha": base,
            "remote": git(repo, "remote", "get-url", "origin"),
            "status": git(target, "status", "--short")}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default=".")
    parser.add_argument("--branch", required=True)
    parser.add_argument("--path", required=True)
    args = parser.parse_args()
    try:
        print(json.dumps(prepare_worktree(args.repo, args.branch, args.path), indent=2))
    except (ValueError, subprocess.CalledProcessError) as error:
        print(f"Worktree preparation failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
