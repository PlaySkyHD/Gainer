#!/usr/bin/env python3
"""Refresh the worktree-local, ignored code graph before Claude/Codex sessions.

The hook starts a detached worker and waits at most SYNC_BUDGET seconds for
it. A longer build continues in the background; agents then run
``graphify_session_start.py --wait`` before they navigate the graph.
"""

import errno
import json
import os
import shutil
import subprocess
import sys
import time
import uuid
from contextlib import contextmanager
from pathlib import Path

SYNC_BUDGET = 45
BUILD_TIMEOUT = 180
LOCK_TIMEOUT = 180
LOST_GRACE = 5
POLL_INTERVAL = 0.1
REPLACE_ATTEMPTS = 20
GIT = "git"
GRAPH_DIRECTORY = "graphify-out"
GRAPH_FILE = "graph.json"
AST_CACHE = Path("cache") / "ast"
STATUS_FILE = "session-start.status"
RUN_FILE = "session-start.run"
LOG_FILE = "session-start.log"
LOCK_FILE = "session-start.lock"
SCRIPT = Path(__file__).resolve()
WAIT_COMMAND = "python3 .agents/hooks/graphify_session_start.py --wait"
BACKGROUND = (
    f"Graphify-Aufbau läuft im Hintergrund weiter (Log: {GRAPH_DIRECTORY}/{LOG_FILE})."
    " Der Graph ist noch nicht als aktuell bestätigt."
    f" Vor der ersten Graph-Navigation `{WAIT_COMMAND}` ausführen;"
    " kein paralleles `graphify update .` starten. Bis dahin Quellen direkt lesen."
)


def run_git(cwd, *args):
    result = subprocess.run(
        [GIT, *args],
        cwd=cwd,
        check=True,
        capture_output=True,
        text=True,
        timeout=10,
    )
    return result.stdout.strip()


def git_root(cwd):
    return Path(run_git(cwd, "rev-parse", "--show-toplevel")).resolve()


def common_dir(root):
    return Path(run_git(root, "rev-parse", "--path-format=absolute", "--git-common-dir")).resolve()


def checkout_candidates(root):
    """Main checkout and linked worktrees, read from Git's metadata without one git call per worktree."""
    common = common_dir(root)
    candidates = [common.parent]
    for gitdir in sorted((common / "worktrees").glob("*/gitdir")):
        try:
            candidates.append(Path(os.fsdecode(gitdir.read_bytes().strip())).parent.resolve())
        except (OSError, ValueError):
            continue
    return [candidate for candidate in candidates if candidate != root]


def graph_mtime(candidate):
    """Modification time of a checkout's graph if it also has an AST cache, else None."""
    directory = candidate / GRAPH_DIRECTORY
    try:
        if not (directory / AST_CACHE).is_dir():
            return None
        return (directory / GRAPH_FILE).stat().st_mtime
    except OSError:
        return None


def cache_source(root):
    """AST cache of the checkout with the newest graph, or None."""
    newest = None
    for candidate in checkout_candidates(root):
        mtime = graph_mtime(candidate)
        if mtime is not None and (newest is None or mtime > newest[0]):
            newest = (mtime, candidate)
    return None if newest is None else newest[1] / GRAPH_DIRECTORY / AST_CACHE


def link_or_copy(source, target):
    try:
        os.link(source, target)
    except FileNotFoundError:
        return  # graphify removed the entry meanwhile; it is rebuilt if needed
    except OSError:
        try:
            shutil.copy2(source, target)
        except FileNotFoundError:
            return


def link_tree(source, staging):
    """Hardlink every cache entry into staging; graphify replaces entries, never edits them in place."""
    staging.mkdir(parents=True)
    pending = [(source, staging)]
    while pending:
        current, target = pending.pop()
        for entry in os.scandir(current):
            destination = target / entry.name
            if entry.is_dir(follow_symlinks=False):
                destination.mkdir()
                pending.append((Path(entry.path), destination))
            elif not entry.name.endswith(".tmp"):
                link_or_copy(entry.path, destination)


def seed_ast_cache(root, directory, log):
    """Link the newest checkout's AST cache into a fresh worktree; never its graph."""
    target = directory / AST_CACHE
    # Build a staging directory and rename it only when complete, so a killed
    # worker never leaves a partial cache that blocks later seeding.
    staging = target.with_name(target.name + ".seeding")
    if target.exists():
        return False
    try:
        source = cache_source(root)
        if source is None:
            return False
        shutil.rmtree(staging, ignore_errors=True)
        link_tree(source, staging)
        staging.rename(target)
        log.write(f"AST-Cache übernommen aus {source}\n")
        log.flush()
        return True
    except (OSError, subprocess.SubprocessError) as error:
        shutil.rmtree(staging, ignore_errors=True)
        log.write(f"AST-Cache nicht übernommen: {error}\n")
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


def acquire(handle, timeout):
    """Lock the handle within timeout seconds; False if another process still holds it."""
    deadline = time.monotonic() + timeout
    while True:
        try:
            try_lock(handle)
            return True
        except OSError as error:
            if error.errno not in (errno.EACCES, errno.EAGAIN):
                raise
        if time.monotonic() >= deadline:
            return False
        time.sleep(POLL_INTERVAL)


@contextmanager
def refresh_lock(directory):
    # Keep the inode in place: unlinking it would let concurrent sessions lock
    # different files. The OS releases the lock even after a crashed worker.
    with (directory / LOCK_FILE).open("a+b") as handle:
        handle.write(b"\0")
        handle.flush()
        if not acquire(handle, LOCK_TIMEOUT):
            raise TimeoutError("Ein anderer Graphify-Sessionstart ist noch aktiv.")
        try:
            yield
        finally:
            unlock(handle)


def lock_is_free(directory):
    try:
        with (directory / LOCK_FILE).open("rb") as handle:
            if not acquire(handle, 0):
                return False
            unlock(handle)
    except FileNotFoundError:
        pass
    return True


def write_atomic(path, text):
    temporary = path.with_name(f"{path.name}.{uuid.uuid4().hex}.tmp")
    temporary.write_text(text, encoding="utf-8")
    for attempt in range(REPLACE_ATTEMPTS):
        try:
            os.replace(temporary, path)
            return
        except PermissionError:
            # Windows refuses to replace a file a waiting reader holds open.
            if attempt == REPLACE_ATTEMPTS - 1:
                temporary.unlink(missing_ok=True)
                raise
            time.sleep(POLL_INTERVAL)


def read_json(path):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    return data if isinstance(data, dict) else None


def read_run(directory):
    try:
        return (directory / RUN_FILE).read_text(encoding="utf-8").strip() or None
    except OSError:
        return None


def check_ignored(root):
    ignored = subprocess.run(
        [GIT, "check-ignore", "--quiet", f"{GRAPH_DIRECTORY}/{GRAPH_FILE}"],
        cwd=root,
        check=False,
        timeout=10,
    )
    if ignored.returncode != 0:
        raise RuntimeError("graphify-out/graph.json muss unversioniert und durch Git ignoriert sein.")


def extract(root, directory):
    executable = graphify_command()
    environment = dict(os.environ, GRAPHIFY_NO_AUTO_REFRESH="1", PYTHONUNBUFFERED="1")
    with (directory / LOG_FILE).open("w", encoding="utf-8") as log:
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
    graph = json.loads((directory / GRAPH_FILE).read_text(encoding="utf-8"))
    edges = graph.get("edges", graph.get("links", []))
    return {"state": "done", "nodes": len(graph["nodes"]), "edges": len(edges), "seeded": seeded}


def build(root, directory):
    try:
        return extract(root, directory)
    except subprocess.TimeoutExpired:
        return {
            "state": "failed",
            "error": f"Graphify nach {BUILD_TIMEOUT} s abgebrochen; siehe {GRAPH_DIRECTORY}/{LOG_FILE}.",
        }
    except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.SubprocessError) as error:
        return {"state": "failed", "error": str(error)}


def publish(directory, run_id, status):
    write_atomic(directory / STATUS_FILE, json.dumps({**status, "run_id": run_id}, ensure_ascii=False))


def newer_success(directory, run_id):
    """Status of a later started run that already built the graph, else None."""
    latest = read_run(directory)
    status = read_json(directory / STATUS_FILE)
    if latest in (None, run_id) or status is None:
        return None
    return status if status.get("run_id") == latest and status.get("state") == "done" else None


def run_worker(root, run_id):
    """Build the graph under the lock and publish the outcome for this run id before releasing it."""
    directory = root / GRAPH_DIRECTORY
    directory.mkdir(exist_ok=True)
    try:
        with refresh_lock(directory):
            if newer_success(directory, run_id) is None:
                publish(directory, run_id, build(root, directory))
    except OSError as error:
        publish(directory, run_id, {"state": "failed", "error": str(error)})


def start_worker(root, run_id):
    """Start the worker detached from the hook: own session or process group, no inherited stdio."""
    creationflags = 0
    if sys.platform == "win32":
        creationflags = subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP
    subprocess.Popen(
        [sys.executable, str(SCRIPT), "--worker", run_id],
        cwd=root,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        creationflags=creationflags,
        start_new_session=sys.platform != "win32",
    )


def wait_for_run(directory, run_id, timeout):
    """Status of run_id, or of a later started run that already built the graph; None after timeout seconds."""
    deadline = time.monotonic() + timeout
    while True:
        status = read_json(directory / STATUS_FILE)
        if status and status.get("run_id") == run_id:
            return status
        newer = newer_success(directory, run_id)
        if newer:
            return newer
        if time.monotonic() >= deadline:
            return None
        time.sleep(POLL_INTERVAL)


def describe(status):
    """One-line result and whether it is a warning."""
    if status.get("state") == "done":
        note = " (AST-Cache aus aktuellstem Checkout übernommen)" if status.get("seeded") else ""
        return (
            f"Graphify Code-only aktualisiert{note}: {status.get('nodes')} Knoten, {status.get('edges')} Beziehungen.",
            False,
        )
    return f"Graphify-Sessionstart fehlgeschlagen: {status.get('error', 'unbekannter Fehler')}", True


def session_start(root):
    """Start a worker and wait up to SYNC_BUDGET; returns (context, system message or None)."""
    check_ignored(root)
    directory = root / GRAPH_DIRECTORY
    directory.mkdir(exist_ok=True)
    run_id = uuid.uuid4().hex
    write_atomic(directory / RUN_FILE, run_id)
    try:
        graphify_command()
        start_worker(root, run_id)
    except (OSError, RuntimeError) as error:
        # Record the failure so --wait does not confirm an older run's graph,
        # unless a later started run already took over.
        if read_run(directory) == run_id:
            publish(directory, run_id, {"state": "failed", "error": str(error)})
        raise
    status = wait_for_run(directory, run_id, SYNC_BUDGET)
    if status is None:
        return BACKGROUND, BACKGROUND
    message, warning = describe(status)
    return context_for(message, warning), message if warning else None


def context_for(message, warning):
    if warning:
        return (
            message + " Der Graph ist nicht als aktuell bestätigt; bis zur Reparatur direkt im Quellcode recherchieren."
        )
    return message + (
        " Lokal unter graphify-out/graph.json, nicht in Git. Zur Code-Navigation graphify query verwenden;"
        " Markdown wie Skills, Regeln und Specs enthält der Graph nicht, dort direkt git grep."
    )


def report(context, system_message=None):
    payload = {"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": context}}
    if system_message:
        payload["systemMessage"] = system_message
    print(json.dumps(payload, ensure_ascii=False))


def hook():
    try:
        event = json.load(sys.stdin)
        if not isinstance(event, dict):
            raise ValueError("Hook-Eingabe muss ein JSON-Objekt sein.")
        root = git_root(Path(event.get("cwd") or os.getcwd()))
        report(*session_start(root))
    except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.SubprocessError) as error:
        message = f"Graphify-Sessionstart fehlgeschlagen: {error}"
        report(context_for(message, True), message)
    # SessionStart cannot reliably block both clients. Always provide explicit
    # failure context rather than silently using an old graph or losing output.


def wait_result(directory):
    """Status of the latest run; a failure if none is known, the worker ended without status or time ran out."""
    deadline = time.monotonic() + BUILD_TIMEOUT + LOCK_TIMEOUT
    lost_since = None
    while time.monotonic() < deadline:
        run_id = read_run(directory)
        status = read_json(directory / STATUS_FILE)
        if run_id is None:
            return {"state": "failed", "error": "Kein Graphify-Sessionstart gefunden; Hook erneut ausführen."}
        if status and status.get("run_id") == run_id:
            return status
        if not lock_is_free(directory):
            lost_since = None
        elif lost_since is None:
            lost_since = time.monotonic()
        elif time.monotonic() - lost_since >= LOST_GRACE:
            return {"state": "failed", "error": "Der Graphify-Lauf endete ohne Ergebnis; Hook erneut ausführen."}
        time.sleep(POLL_INTERVAL)
    return {
        "state": "failed",
        "error": f"Kein Ergebnis nach {BUILD_TIMEOUT + LOCK_TIMEOUT} s; siehe {GRAPH_DIRECTORY}/{LOG_FILE}.",
    }


def wait():
    try:
        directory = git_root(Path(os.getcwd())) / GRAPH_DIRECTORY
    except (OSError, subprocess.SubprocessError) as error:
        print(f"Graphify-Sessionstart fehlgeschlagen: {error}")
        return 1
    message, warning = describe(wait_result(directory))
    print(message)
    return 1 if warning else 0


def worker(run_id):
    if uuid.UUID(hex=run_id).hex != run_id:
        raise ValueError("Ungültige Lauf-Id.")
    run_worker(git_root(Path(os.getcwd())), run_id)


def main(argv=None):
    arguments = sys.argv[1:] if argv is None else argv
    if arguments == ["--wait"]:
        return wait()
    if len(arguments) == 2 and arguments[0] == "--worker":
        worker(arguments[1])
    else:
        hook()
    return 0


if __name__ == "__main__":
    sys.exit(main())
