#!/usr/bin/env python3
"""Fetch origin/main and create a fresh worktree on its exact SHA."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import sys

IGNORE_CHECK_TIMEOUT = 20


def git(repo, *args):
    # Repository paths are working directories, never command-line arguments.
    return subprocess.run(["git", *args], cwd=repo, check=True,
                          capture_output=True, text=True).stdout.strip()


def require_ignored_inside(repo, target):
    """Reject a target inside the repository unless Git confirms it is ignored."""
    try:
        relative = target.relative_to(repo)
    except ValueError:
        return  # External targets never appear in the user's status.
    # Fixed argv; the path travels NUL-terminated over stdin, never as an argument.
    result = subprocess.run(["git", "check-ignore", "-q", "--no-index", "--stdin", "-z"],
                            cwd=repo, input=f"{relative.as_posix()}\0", capture_output=True,
                            text=True, timeout=IGNORE_CHECK_TIMEOUT)
    if result.returncode == 1:
        raise ValueError("Worktree path inside the repository must be git-ignored; "
                         "choose an ignored or external path")
    if result.returncode != 0:
        raise subprocess.CalledProcessError(result.returncode, result.args,
                                            result.stdout, result.stderr)


def prepare_worktree(repo, branch, path):
    if branch in {"main", "master"} or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._/-]*", branch):
        raise ValueError("Use a new feature branch with plain letters, digits, dots, slashes or hyphens")
    repo = Path(repo).expanduser().resolve(strict=True)
    if not repo.is_dir():
        raise ValueError("Repository must be a directory")
    repo = Path(git(repo, "rev-parse", "--show-toplevel")).resolve()
    target = Path(path).expanduser()
    if not target.is_absolute():
        raise ValueError("Worktree path must be absolute")
    target = target.resolve()
    if target.exists():
        raise ValueError("Worktree target already exists; inspect it for resumption")
    git(repo, "check-ref-format", "--branch", branch)
    exists = subprocess.run(["git", "show-ref", "--verify", "--quiet",
                             f"refs/heads/{branch}"], cwd=repo)
    if exists.returncode != 1:
        raise ValueError("Branch already exists or could not be inspected")
    require_ignored_inside(repo, target)
    # No local main checkout, stale fallback, forced fetch or user-change cleanup.
    git(repo, "fetch", "origin", "refs/heads/main:refs/remotes/origin/main")
    base = git(repo, "rev-parse", "--verify", "refs/remotes/origin/main^{commit}")
    git(repo, "worktree", "add", "-b", branch, "--", str(target), base)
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
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        detail = (getattr(error, "stderr", None) or "").strip()
        print(f"Worktree preparation failed: {error}" + (f" ({detail})" if detail else ""),
              file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
