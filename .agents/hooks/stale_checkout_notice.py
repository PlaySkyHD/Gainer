#!/usr/bin/env python3
"""Tell Claude/Codex sessions when the checkout lacks commits from origin/main.

Read-only apart from the explicit fetch of the remote-tracking ref: no merge,
checkout, reset or stash. Always exits 0 so a client start is never blocked.
"""

import json
import os
from pathlib import Path
import subprocess
import sys

FETCH_TIMEOUT = 20
GIT_TIMEOUT = 10
REV_PARSE = "rev-parse"
MAIN_REF = "refs/remotes/origin/main"
FETCH_REFSPEC = f"refs/heads/main:{MAIN_REF}"
UNCONFIRMED = "Aktualität gegenüber origin/main nicht bestätigt"
SOURCE_HINT = (
    "Skills und Regeln aus diesem Arbeitsbaum enthalten nicht alle aktuellen main-Änderungen. "
    "Vor Regelarbeit den Stand aktualisieren oder Regeln aus origin/main lesen; "
    "Batch-Vorgehen: .agents/skills/batch-delivery.md (Skillbasis vor dem Preflight)."
)


class CheckError(Exception):
    """A step failed; the message never contains Git output or remote URLs."""


class GitExit(CheckError):
    """Git ran but returned a non-zero exit code."""


def git(root, *args, timeout=GIT_TIMEOUT):
    environment = dict(os.environ, GIT_TERMINAL_PROMPT="0", LC_ALL="C")
    try:
        result = subprocess.run(
            ["git", *args], cwd=root, env=environment, stdin=subprocess.DEVNULL,
            capture_output=True, text=True, timeout=timeout, check=False,
        )
    except FileNotFoundError:
        raise CheckError("Git ist nicht verfügbar.") from None
    except subprocess.TimeoutExpired:
        raise CheckError(f"git {args[0]} nach {timeout} s abgebrochen.") from None
    if result.returncode != 0:
        raise GitExit(f"git {args[0]} meldet Exit {result.returncode}.")
    return result.stdout.strip()


def git_root(cwd):
    if not cwd.is_dir():
        raise CheckError("Arbeitsverzeichnis der Session existiert nicht.")
    try:
        return Path(git(cwd, REV_PARSE, "--show-toplevel")).resolve()
    except GitExit:
        raise CheckError("Arbeitsverzeichnis ist kein Git-Repository.") from None


def fetch_main(root):
    try:
        git(root, "fetch", "--quiet", "--no-tags", "--no-write-fetch-head",
            "origin", FETCH_REFSPEC, timeout=FETCH_TIMEOUT)
    except CheckError as error:
        raise CheckError(f"origin/main konnte nicht geholt werden: {error}") from None


def compare(root):
    head = git(root, REV_PARSE, "--verify", "HEAD^{commit}")
    try:
        main = git(root, REV_PARSE, "--verify", f"{MAIN_REF}^{{commit}}")
    except GitExit:
        raise CheckError("origin/main fehlt lokal.") from None
    missing = int(git(root, "rev-list", "--count", f"HEAD..{MAIN_REF}"))
    own = int(git(root, "rev-list", "--count", f"{MAIN_REF}..HEAD"))
    return head, main, missing, own


def notice(root, head, main, missing, own):
    if missing == 0:
        return None
    shas = f"HEAD {head[:12]}, origin/main {main[:12]}"
    if own == 0:
        state = f"Dieser Arbeitsbaum ({root}) ist {missing} Commits hinter origin/main ({shas})."
    else:
        state = (
            f"Dieser Arbeitsbaum ({root}) ist von origin/main abgewichen: {missing} main-Commits fehlen, "
            f"{own} eigene Commits liegen nicht auf main ({shas}). Ein Fast-forward ist nicht möglich."
        )
    return f"{state} {SOURCE_HINT}"


def emit(context, *, warning=None):
    payload = {"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": context}}
    if warning:
        payload["systemMessage"] = warning
    print(json.dumps(payload, ensure_ascii=False))


def read_cwd():
    try:
        event = json.load(sys.stdin)
    except ValueError:
        raise CheckError("Hook-Eingabe ist kein gültiges JSON.") from None
    if not isinstance(event, dict):
        raise CheckError("Hook-Eingabe muss ein JSON-Objekt sein.")
    cwd = event.get("cwd") or os.getcwd()
    if not isinstance(cwd, str):
        raise CheckError("Feld cwd der Hook-Eingabe ist kein Pfad.")
    return Path(cwd)


def check():
    root = git_root(read_cwd())
    fetch_main(root)
    return notice(root, *compare(root))


def main():
    try:
        message = check()
    except (CheckError, OSError, ValueError) as error:
        warning = f"{UNCONFIRMED}: {error}"
        emit(f"{warning} Skills und Regeln aus diesem Arbeitsbaum gelten nicht als aktuell.", warning=warning)
        return 0
    if message:
        emit(message)
    return 0


if __name__ == "__main__":
    sys.exit(main())
