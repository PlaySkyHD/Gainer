"""Compare a manual production deploy with the latest published release (deploy.yml, #627).

Prints a Markdown hint for the job summary on stdout and a workflow warning on stderr when the
deployed commit differs from the release or the comparison fails. Always exits 0: the hint must
never block a deploy.
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import github_api

REPO = re.compile(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+")
SHA = re.compile(r"[0-9a-f]{40}")
TAG = re.compile(r"v\d+\.\d+\.\d+")
HEADING = "### Release-Abgleich\n\n"
UNAVAILABLE = "Release-Abgleich nicht möglich"


class HintError(Exception):
    pass


def latest_release(repo):
    """Return (tag, sha) of the latest published release, or None when there is none."""
    try:
        release = github_api.request("GET", f"repos/{repo}/releases/latest")
    except subprocess.SubprocessError as error:
        raise HintError(f"GitHub CLI failed: {type(error).__name__}") from error
    except OSError as error:
        if "HTTP 404" in str(error):
            return None
        raise HintError(github_api.diagnostic(error)) from error
    tag = release.get("tag_name") if isinstance(release, dict) else None
    if not isinstance(tag, str) or not TAG.fullmatch(tag):
        raise HintError("latest release has no valid tag")
    try:
        commit = github_api.request("GET", f"repos/{repo}/commits/{tag}")
    except subprocess.SubprocessError as error:
        raise HintError(f"GitHub CLI failed: {type(error).__name__}") from error
    except OSError as error:
        raise HintError(github_api.diagnostic(error)) from error
    sha = commit.get("sha") if isinstance(commit, dict) else None
    if not isinstance(sha, str) or not SHA.fullmatch(sha):
        raise HintError("release commit has no valid SHA")
    return tag, sha


def hint(repo, sha):
    """Return (summary markdown, warning or None)."""
    if not isinstance(repo, str) or not REPO.fullmatch(repo) or not isinstance(sha, str) or not SHA.fullmatch(sha):
        return (
            f"{UNAVAILABLE}: ungültiges Repository oder ungültige SHA.\n",
            f"{UNAVAILABLE}: invalid repository or SHA.",
        )
    try:
        release = latest_release(repo)
    except (HintError, ValueError) as error:
        return f"{UNAVAILABLE}.\n", f"{UNAVAILABLE}: {error}"
    if release is None:
        return "Noch kein veröffentlichtes Release.\n", None
    tag, release_sha = release
    if release_sha == sha:
        return f"Deploy entspricht Release `{tag}`.\n", None
    message = f"Deploy weicht von Release `{tag}` (`{release_sha[:7]}`) ab."
    return f"{message}\n", message


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo")
    parser.add_argument("--sha")
    args, _unknown = parser.parse_known_args(argv)
    summary, warning = hint(args.repo, args.sha)
    print(HEADING + summary, end="")
    if warning:
        print("::warning::" + " ".join(str(warning).split()), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
