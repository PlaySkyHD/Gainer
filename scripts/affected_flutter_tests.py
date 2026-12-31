#!/usr/bin/env python3
"""List the Flutter tests affected by the current diff and print the command that runs them.

  scripts/affected_flutter_tests.py [--base <ref>] [--shards <n>]

Changed files are the Dart files under apps/mobile/lib and apps/mobile/test that differ from the
merge base with --base (default origin/main): commits, index, unstaged, untracked and deleted files.
A file whose changes are only comment lines (// or ///) and blank lines does not count; it is named on
stderr. It counts when in doubt: triple quotes, a block comment or a // @dart line on either side.
A test is affected when it changed itself, or when it imports a changed file or a direct user of one
(one level, read from the import/export/part directives of the working tree). A changed
flutter_test_config.dart, or one that imports a changed file, affects every test in its directory. A change under
lib/ui/core affects every screen: test/ui, test/mobile_shell_test.dart and
test/data/services/mobile_auth_controller_test.dart.

Output, one path per line relative to apps/mobile: tests under test/ui/training (more than
10 minutes as a whole) and directly under test/ as files, all others as their directory. The last
line is the ready command `TZ=Europe/Berlin flutter test --reporter failures-only <paths>`, to run in
apps/mobile (the script itself works from any directory, e.g. `python3 ../../scripts/affected_flutter_tests.py`); off
x86-64 Linux it also excludes the golden tests, which only match there.

A selection with test/ui/training as a whole or more than 100 test files takes more than 10 minutes; a
note then says so and suggests --shards <n>. From two shards on, the last lines are one command per
shard instead. The shards split the test files by size as in CI (never more shards than files), and a
new temp directory holds their file lists and JSON reports. Run them one after the other. A shard is
finished when its report has an event with "type":"done" and "success":true; after an abort, repeat
only the commands of the other shards.

Exit codes: 0 with affected tests or the note "keine Dart-Tests betroffen", 2 on a Git error or
an unknown base, on invalid arguments, or when --shards meets a file name the shell would change.
"""

import argparse
import math
import os
import platform
import re
import shlex
import sys
import tempfile
from collections.abc import Iterable
from pathlib import Path, PurePosixPath

# Git access and ref resolution are shared with the cognitive-complexity check.
sys.path.insert(0, str(Path(__file__).resolve().parent))
# The split of the test files is shared with the CI shards.
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "apps/mobile/tool"))
from check_dart_cognitive_complexity import SHA, CheckError, git, resolve_commit
from test_shard import shards as split_by_size

ROOT = Path(__file__).resolve().parents[1]
MOBILE = "apps/mobile"
LIB = f"{MOBILE}/lib"
TEST = f"{MOBILE}/test"
TEST_PREFIX = f"{TEST}/"
PACKAGE = "package:gainer_mobile/"
CORE = f"{LIB}/ui/core/"
CORE_TESTS = ("test/ui", "test/mobile_shell_test.dart", "test/data/services/mobile_auth_controller_test.dart")
SINGLE_FILE_DIRS = ("test/ui/training",)
LONG_RUN = "test/ui/training"
LONG_RUN_FILES = 100
TEST_CONFIG = "flutter_test_config.dart"
# import/export/part directives up to their semicolon; "part of" names the owning library instead.
DIRECTIVE = re.compile(r"^[ \t]*(import|export|part)\b(?![ \t]+of\b)([^;]*);", re.MULTILINE)
URI = re.compile(r"""['"]([^'"]+)['"]""")
# With one of these in the file, a line starting with // may be more than a comment.
AMBIGUOUS = re.compile(r"'''|\"{3}|/\*|^[ \t]*//[ \t]*@dart\b", re.MULTILINE)
COMMENTS_ONLY = "nur Kommentare geändert"
NONE_AFFECTED = "keine Dart-Tests betroffen"
BACKGROUND_HINT = "mit run_in_background starten (> 10 min) oder mit --shards {} aufteilen"
SHARD_HINT = "je Teil mit run_in_background starten, nacheinander"
REFERENCE_PLATFORMS = {("Linux", "x86_64"), ("Linux", "AMD64")}


def changed_files(root, base):
    """Dart files under lib and test that differ from the merge base, deleted ones included."""
    base_sha = resolve_commit(root, base)
    head_sha = resolve_commit(root, "HEAD")
    merge_base = git(root, "merge-base", base_sha, head_sha).strip()
    if not SHA.fullmatch(merge_base):
        raise CheckError("keine Merge-Basis gefunden")
    # --no-renames reports a rename as deletion plus addition, so importers of the old path count too.
    changed = git(
        root, "diff", "--name-only", "-z", "--no-renames", "--diff-filter=ACMRTD", merge_base, "--", LIB, TEST
    )
    untracked = git(root, "ls-files", "--others", "--exclude-standard", "-z", "--", LIB, TEST)
    paths = sorted({path for path in (changed + untracked).split("\0") if path.endswith(".dart")})
    comments_only = [path for path in paths if only_comments_changed(root, merge_base, path)]
    for path in comments_only:
        print(f"{COMMENTS_ONLY}: {path}", file=sys.stderr)
    return [path for path in paths if path not in comments_only]


def only_comments_changed(root, merge_base, path):
    """Whether the file differs from the merge base only in comment and blank lines; False when in doubt."""
    try:
        before = git(root, "show", f"{merge_base}:{path}")
        after = (root / path).read_text(encoding="utf-8")
    except (CheckError, OSError, UnicodeDecodeError):
        return False  # new, deleted or unreadable
    if AMBIGUOUS.search(before) or AMBIGUOUS.search(after):
        return False
    return code_lines(before) == code_lines(after)


def code_lines(text):
    # Not splitlines(): it also splits at characters that may stand inside a Dart string.
    return [line for line in text.split("\n") if line.strip() and not line.lstrip().startswith("//")]


def dart_files(root):
    found: list[str] = []
    for top in (LIB, TEST):
        directory = root / top
        if directory.is_dir():
            found.extend(path.relative_to(root).as_posix() for path in directory.rglob("*.dart") if path.is_file())
    return sorted(found)


def resolve_uri(source, uri):
    """Map a directive URI to a repository path; None for dart: and other packages."""
    if uri.startswith(PACKAGE):
        return f"{LIB}/{uri[len(PACKAGE) :]}"
    if ":" in uri:
        return None
    return os.path.normpath(f"{PurePosixPath(source).parent}/{uri}").replace(os.sep, "/")


def read_directives(root, path):
    """Return (imported paths, part paths) of one Dart file; unreadable files have none."""
    try:
        text = (root / path).read_text(encoding="utf-8-sig")
    except (OSError, UnicodeDecodeError):
        return set(), set()
    imports: set[str] = set()
    parts: set[str] = set()
    for keyword, body in DIRECTIVE.findall(text):
        for uri in URI.findall(body):
            target = resolve_uri(path, uri)
            if target is not None:
                imports.add(target)
                if keyword == "part":
                    parts.add(target)
    return imports, parts


def build_graph(root):
    """Map each Dart file to the files it imports, and each part file to its libraries."""
    imports: dict[str, set[str]] = {}
    owners: dict[str, set[str]] = {}
    for path in dart_files(root):
        imports[path], parts = read_directives(root, path)
        for part in parts:
            owners.setdefault(part, set()).add(path)
    return imports, owners


def affected_tests(root, changed):
    """Affected test files and fixed paths (both relative to apps/mobile) for the changed files."""
    imports, owners = build_graph(root)
    seeds = set(changed)
    for path in changed:
        seeds |= owners.get(path, set())
    users = {path for path, targets in imports.items() if targets & seeds}
    reached = seeds | users
    tests = {
        path
        for path, targets in imports.items()
        if path.startswith(TEST_PREFIX) and path.endswith("_test.dart") and (path in reached or targets & reached)
    }
    targets = {relative(path) for path in tests}
    fixed = set(CORE_TESTS) if any(path.startswith(CORE) for path in seeds) else set()
    fixed.update(
        relative(str(PurePosixPath(path).parent))
        for path in reached
        if path.startswith(TEST_PREFIX) and PurePosixPath(path).name == TEST_CONFIG and (root / path).is_file()
    )
    return targets, fixed


def relative(path):
    return path[len(MOBILE) + 1 :]


def condense(targets, fixed=()):
    """Tests under the single-file directories and directly under test/ stay files; others become directories.

    Fixed paths stay as they are; a path inside another selected directory is dropped.
    """
    paths = set(fixed)
    for target in targets:
        parent = str(PurePosixPath(target).parent)
        keep_file = parent == "test" or any(target.startswith(f"{directory}/") for directory in SINGLE_FILE_DIRS)
        paths.add(target if keep_file else parent)
    return sorted(path for path in paths if not any(path.startswith(f"{other}/") for other in paths if other != path))


def is_reference_platform(system, machine):
    return (system, machine) in REFERENCE_PLATFORMS


def command(arguments, system, machine):
    flags = ["--reporter", "failures-only"]
    if not is_reference_platform(system, machine):
        flags += ["--exclude-tags", "golden"]
    return " ".join(["TZ=Europe/Berlin", "flutter", "test", *flags, *arguments])


def test_files(root, paths):
    """Existing test files of the selected files and directories, relative to apps/mobile."""
    mobile = root / MOBILE
    found: set[Path] = set()
    for path in paths:
        selected = mobile / path
        found.update(selected.rglob("*_test.dart") if selected.is_dir() else [selected])
    return sorted(path.relative_to(mobile).as_posix() for path in found if path.is_file())


def runs_long(paths: Iterable[str], file_count: int):
    return file_count > LONG_RUN_FILES or any(path == LONG_RUN or LONG_RUN.startswith(f"{path}/") for path in paths)


def shard_commands(root, files, total, system, machine):
    """Write one file list per shard to a new temp directory and return the commands that read them."""
    unsafe = [file for file in files if shlex.quote(file) != file]
    if unsafe:
        # $(cat ...) splits at spaces and expands patterns, which would silently run other tests.
        raise CheckError(f"Dateiname nicht für --shards geeignet: {', '.join(unsafe)}")
    mobile = root / MOBILE
    # Files of size 0 do not add to the load, so a shard can stay empty; flutter test would then run everything.
    split = [shard for shard in split_by_size([mobile / file for file in files], total) if shard]
    directory = Path(tempfile.mkdtemp(prefix="affected-flutter-"))
    commands = []
    for number, shard in enumerate(split, start=1):
        listing = directory / f"files-{number}.txt"
        text = "".join(f"{path.relative_to(mobile).as_posix()}\n" for path in shard)
        listing.write_text(text, encoding="utf-8", newline="\n")
        report_option = f"json:{shlex.quote(str(directory / f'affected-{number}.json'))}"
        arguments = ["--file-reporter", report_option, f"$(cat {shlex.quote(str(listing))})"]
        commands.append(command(arguments, system, machine))
    return commands


def report(root, paths, shards, system, machine):
    if not paths:
        print(NONE_AFFECTED)
        return
    files = test_files(root, paths)
    shards = min(shards, len(files))
    commands = shard_commands(root, files, shards, system, machine) if shards > 1 else [command(paths, system, machine)]
    for path in paths:
        print(path)
    if runs_long(paths, len(files)):
        suggested = max(2, math.ceil(len(files) / LONG_RUN_FILES))
        print(SHARD_HINT if shards > 1 else BACKGROUND_HINT.format(suggested))
    print("\n".join(commands))


def shard_count(text):
    count = int(text)
    if count < 1:
        raise argparse.ArgumentTypeError("mindestens 1")
    return count


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument(
        "--base", default="origin/main", help="Vergleichsbasis für geänderte Dateien (Standard origin/main)"
    )
    parser.add_argument("--shards", type=shard_count, default=1, help="Zahl der Teile für lange Läufe (Standard 1)")
    return parser.parse_args(argv)


def main(argv=None, root=ROOT, platform_info=None):
    args = parse_args(argv)
    system, machine = platform_info or (platform.system(), platform.machine())
    root = Path(root)
    try:
        changed = changed_files(root, args.base)
        report(root, condense(*affected_tests(root, changed)), args.shards, system, machine)
    except CheckError as error:
        print(f"Fehler: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
