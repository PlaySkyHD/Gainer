#!/usr/bin/env python3
"""Check Sonar S3776 (cognitive complexity, at most 15) for Dart code in apps/mobile/lib.

  scripts/check_dart_cognitive_complexity.py [--base <ref> | --all]

Without --all, checks the current content of every Dart file under apps/mobile/lib that
differs from the merge base with --base (default origin/main): commits, index, unstaged
changes and new untracked files. --all checks every file there and needs no Git history.
Generated code (a path part named "generated", *.g.dart) is skipped, as in the Sonar app analysis (mobile.yml).

The metric comes from the pinned Dart package in tools/dart-complexity (setup once:
`dart pub get --enforce-lockfile` there). It is an early local check; Sonar stays binding.

Exit codes: 0 no declaration above 15 (or no file selected), 1 at least one violation,
2 tool error (unknown base, Git, Dart, parser, unreadable file, unexpected output).
"""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LIB = "apps/mobile/lib"
TOOL = "tools/dart-complexity"
MAX_SCORE = 15
GIT_TIMEOUT = 60
DART_TIMEOUT = 600
SHA = re.compile(r"[0-9a-f]{40}")
FILES = "Dateien geprüft"


class CheckError(Exception):
    pass


def git(root, *args, stdin=None):
    try:
        result = subprocess.run(
            ["git", *args], cwd=root, input=stdin, capture_output=True, text=True, timeout=GIT_TIMEOUT, check=False
        )
    except (OSError, subprocess.TimeoutExpired) as error:
        raise CheckError(f"git {args[0]} fehlgeschlagen: {error}") from error
    if result.returncode != 0:
        raise CheckError(f"git {args[0]} fehlgeschlagen: {result.stderr.strip()[:500]}")
    return result.stdout


def resolve_commit(root, ref):
    """Resolve the user-supplied ref over stdin, so it never becomes a git argument."""
    fields = git(root, "cat-file", "--batch-check=%(objectname) %(objecttype)", stdin=f"{ref}^{{commit}}\n").split()
    if len(fields) != 2 or fields[1] != "commit" or not SHA.fullmatch(fields[0]):
        raise CheckError(f"unbekannte Basis {ref!r}")
    return fields[0]


def is_checked_source(relative):
    parts = relative.split("/")
    return relative.endswith(".dart") and not relative.endswith(".g.dart") and "generated" not in parts


def changed_files(root, base):
    base_sha = resolve_commit(root, base)
    head_sha = resolve_commit(root, "HEAD")
    merge_base = git(root, "merge-base", base_sha, head_sha).strip()
    if not SHA.fullmatch(merge_base):
        raise CheckError("keine Merge-Basis gefunden")
    changed = git(root, "diff", "--name-only", "-z", "--diff-filter=ACMRT", merge_base, "--", LIB)
    untracked = git(root, "ls-files", "--others", "--exclude-standard", "-z", "--", LIB)
    return sorted({path for path in (changed + untracked).split("\0") if path})


def all_files(root):
    lib = root / LIB
    if not lib.is_dir():
        raise CheckError(f"{LIB} fehlt")
    found: list[str] = []
    for directory, subdirectories, names in os.walk(lib, onerror=walk_error):
        relative_dir = Path(directory).relative_to(root).as_posix()
        # os.walk does not descend into directory symlinks; their files would be skipped silently.
        links = [name for name in subdirectories if os.path.islink(os.path.join(directory, name))]
        if links:
            raise CheckError(f"{relative_dir}/{links[0]}: Verzeichnis-Symlink wird nicht geprüft")
        found.extend(f"{relative_dir}/{name}" for name in names)
    return sorted(found)


def walk_error(error):
    raise CheckError(f"{error.filename}: nicht lesbar ({error.strerror})")


def read_sources(root, paths):
    """Read each selected file; it must be a regular file inside apps/mobile/lib."""
    lib = os.path.realpath(root / LIB)
    files = []
    for relative in paths:
        resolved = os.path.realpath(root / relative)
        if not resolved.startswith(lib + os.sep):
            raise CheckError(f"{relative}: zeigt aus {LIB} heraus")
        try:
            # utf-8-sig drops a byte order mark, which the strict Dart parser rejects.
            with open(resolved, encoding="utf-8-sig") as handle:
                files.append({"path": relative, "source": handle.read()})
        except (OSError, UnicodeDecodeError) as error:
            raise CheckError(f"{relative}: nicht lesbar ({error})") from error
    return files


def run_dart(root, payload):
    """Run the pinned driver with the JSON payload on stdin; returns (exit code, stdout, stderr)."""
    dart = shutil.which("dart")
    if dart is None:
        raise CheckError("dart nicht gefunden; das bin-Verzeichnis des gepinnten Flutter-SDK in PATH aufnehmen")
    tool = root / TOOL
    if not (tool / ".dart_tool" / "package_config.json").is_file():
        raise CheckError(f"Werkzeug nicht eingerichtet: in {TOOL} `dart pub get --enforce-lockfile` ausführen")
    try:
        result = subprocess.run(
            [dart, "check.dart"],
            cwd=tool,
            input=payload,
            capture_output=True,
            text=True,
            timeout=DART_TIMEOUT,
            check=False,
        )
    except subprocess.TimeoutExpired as error:
        raise CheckError(f"Dart-Treiber überschritt das Zeitlimit von {DART_TIMEOUT} s") from error
    except OSError as error:
        raise CheckError(f"Dart-Treiber nicht startbar: {error}") from error
    return result.returncode, result.stdout, result.stderr


def is_violation(item):
    return (
        isinstance(item, dict)
        and isinstance(item.get("path"), str)
        and isinstance(item.get("name"), str)
        and type(item.get("line")) is int
        and type(item.get("score")) is int
        and item["score"] > MAX_SCORE
    )


def is_error(item):
    return isinstance(item, dict) and isinstance(item.get("path"), str) and isinstance(item.get("message"), str)


def parse_output(returncode, stdout, stderr, expected_files):
    if returncode != 0:
        raise CheckError(f"Dart-Treiber endete mit {returncode}: {stderr.strip()[:500]}")
    try:
        output = json.loads(stdout)
    except json.JSONDecodeError as error:
        raise CheckError(f"Dart-Treiber lieferte kein JSON: {error}") from error
    if (
        not isinstance(output, dict)
        or output.get("checkedFiles") != expected_files
        or not isinstance(output.get("violations"), list)
        or not isinstance(output.get("errors"), list)
    ):
        raise CheckError("Dart-Treiber lieferte eine unerwartete Antwort")
    if not all(map(is_violation, output["violations"])) or not all(map(is_error, output["errors"])):
        raise CheckError("Dart-Treiber lieferte unerwartete Einträge")
    return output["violations"], output["errors"]


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--base", default="origin/main", help="Vergleichsbasis für geänderte Dateien (Standard origin/main)"
    )
    mode.add_argument("--all", action="store_true", help="alle Dateien unter apps/mobile/lib prüfen")
    return parser.parse_args(argv)


def check(args, root, run):
    selected = all_files(root) if args.all else changed_files(root, args.base)
    paths = [path for path in selected if is_checked_source(path)]
    if not paths:
        print(f"0 {FILES}, keine Dart-Datei unter {LIB} ausgewählt.")
        return 0
    files = read_sources(root, paths)
    returncode, stdout, stderr = run(root, json.dumps({"files": files}))
    violations, errors = parse_output(returncode, stdout, stderr, len(files))
    if errors:
        details = "\n".join(f"{item['path']}: {item['message']}" for item in errors)
        raise CheckError(f"{len(errors)} Datei(en) nicht prüfbar:\n{details}")
    for item in sorted(violations, key=lambda v: (v["path"], v["line"], v["name"])):
        print(f"{item['path']}:{item['line']}: {item['name']} – score {item['score']} > {MAX_SCORE}")
    print(f"{len(files)} {FILES}, {len(violations)} Verstöße (S3776, höchstens {MAX_SCORE}).")
    return 1 if violations else 0


def main(argv=None, root=ROOT, run_dart=run_dart):
    args = parse_args(argv)
    try:
        return check(args, Path(root), run_dart)
    except CheckError as error:
        print(f"Fehler: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
