#!/usr/bin/env python3
"""Refresh the worktree-local, ignored code graph before Claude/Codex sessions."""

import errno
import json
import os
import shutil
import subprocess
import sys
import time
from contextlib import contextmanager
from pathlib import Path

BUILD_TIMEOUT = 180
LOCK_TIMEOUT = 180
GIT = "git"
GRAPH_DIRECTORY = "graphify-out"
AST_CACHE = Path("cache") / "ast"


def git_root(cwd):
    result = subprocess.run(
        [GIT, "rev-parse", "--show-toplevel"],
        cwd=cwd,
        check=True,
        capture_output=True,
        text=True,
        timeout=10,
    )
    return Path(result.stdout.strip()).resolve()


def main_checkout(root):
    result = subprocess.run(
        [GIT, "rev-parse", "--path-format=absolute", "--git-common-dir"],
        cwd=root,
        check=True,
        capture_output=True,
        text=True,
        timeout=10,
    )
    return Path(result.stdout.strip()).resolve().parent


def seed_ast_cache(root, directory, log):
    """Copy the main checkout's AST cache into a fresh worktree; never its graph."""
    target = directory / AST_CACHE
    # Copy into a staging directory and rename it only when complete, so a
    # killed session never leaves a partial cache that blocks later seeding.
    staging = target.with_name(target.name + ".seeding")
    if target.exists():
        return False
    try:
        source_root = main_checkout(root)
        source = source_root / GRAPH_DIRECTORY / AST_CACHE
        if source_root == root or not source.is_dir():
            return False
        shutil.rmtree(staging, ignore_errors=True)
        # Graphify writes entries via *.tmp + replace; such files may vanish mid-copy.
        shutil.copytree(source, staging, ignore=shutil.ignore_patterns("*.tmp"))
        staging.rename(target)
        return True
    except (OSError, subprocess.SubprocessError) as error:
        shutil.rmtree(staging, ignore_errors=True)
        log.write(f"AST-Cache aus Hauptcheckout nicht übernommen: {error}\n")
        log.flush()
        return False


def graphify_command():
    executable = shutil.which("graphify")
    if executable:
        return executable
    local = Path.home() / ".local" / "bin" / ("graphify.exe" if os.name == "nt" else "graphify")
    if local.is_file():
        return str(local)
    raise RuntimeError("Graphify fehlt. graphifyy installieren und graphify im PATH bereitstellen.")


def try_lock(handle):
    if sys.platform == "win32":
        import msvcrt

        handle.seek(0)
        msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
    else:
        import fcntl

        fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)


def unlock(handle):
    if sys.platform == "win32":
        import msvcrt

        handle.seek(0)
        msvcrt.locking(handle.fileno(), msvcrt.LK_UNLCK, 1)
    else:
        import fcntl

        fcntl.flock(handle, fcntl.LOCK_UN)


@contextmanager
def refresh_lock(directory):
    # Keep the inode in place: unlinking it would let concurrent sessions lock
    # different files. The OS releases the lock even after a crashed session.
    with (directory / "session-start.lock").open("a+b") as handle:
        handle.write(b"\0")
        handle.flush()
        deadline = time.monotonic() + LOCK_TIMEOUT
        while True:
            try:
                try_lock(handle)
                break
            except OSError as error:
                if error.errno not in (errno.EACCES, errno.EAGAIN):
                    raise
                if time.monotonic() >= deadline:
                    raise TimeoutError("Ein anderer Graphify-Sessionstart ist noch aktiv.") from None
                time.sleep(0.1)
        try:
            yield
        finally:
            unlock(handle)


def refresh(root):
    ignored = subprocess.run(
        [GIT, "check-ignore", "--quiet", f"{GRAPH_DIRECTORY}/graph.json"],
        cwd=root,
        check=False,
        timeout=10,
    )
    if ignored.returncode != 0:
        raise RuntimeError("graphify-out/graph.json muss unversioniert und durch Git ignoriert sein.")
    executable = graphify_command()
    directory = root / GRAPH_DIRECTORY
    directory.mkdir(exist_ok=True)
    with refresh_lock(directory):
        environment = dict(os.environ, GRAPHIFY_NO_AUTO_REFRESH="1", PYTHONUNBUFFERED="1")
        with (directory / "session-start.log").open("w", encoding="utf-8") as log:
            seeded = seed_ast_cache(root, directory, log)
            result = subprocess.run(
                [executable, "extract", ".", "--code-only", "--no-cluster", "--max-workers", "2"],
                cwd=root,
                env=environment,
                stdin=subprocess.DEVNULL,
                stdout=log,
                stderr=subprocess.STDOUT,
                timeout=BUILD_TIMEOUT,
                check=False,
            )
        if result.returncode != 0:
            raise RuntimeError(f"Graphify meldet Exit {result.returncode}; siehe graphify-out/session-start.log.")
        graph = json.loads((directory / "graph.json").read_text(encoding="utf-8"))
        nodes = graph["nodes"]
        edges = graph.get("edges", graph.get("links", []))
        seeded_note = " (AST-Cache aus Hauptcheckout übernommen)" if seeded else ""
        return f"Graphify Code-only aktualisiert{seeded_note}: {len(nodes)} Knoten, {len(edges)} Beziehungen."


def report(message, *, warning=False):
    context = message
    if warning:
        context += " Der Graph ist nicht als aktuell bestätigt; bis zur Reparatur direkt im Quellcode recherchieren."
    else:
        context += (
            " Lokal unter graphify-out/graph.json, nicht in Git. Zur Code-Navigation graphify query verwenden;"
            " Markdown wie Skills, Regeln und Specs enthält der Graph nicht, dort direkt git grep."
        )
    payload = {"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": context}}
    if warning:
        payload["systemMessage"] = message
    print(json.dumps(payload, ensure_ascii=False))


def main():
    try:
        event = json.load(sys.stdin)
        if not isinstance(event, dict):
            raise ValueError("Hook-Eingabe muss ein JSON-Objekt sein.")
        root = git_root(Path(event.get("cwd") or os.getcwd()))
        report(refresh(root))
    except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.SubprocessError) as error:
        report(f"Graphify-Sessionstart fehlgeschlagen: {error}", warning=True)
    # SessionStart cannot reliably block both clients. Always provide explicit
    # failure context rather than silently using an old graph or losing output.
    return 0


if __name__ == "__main__":
    sys.exit(main())
