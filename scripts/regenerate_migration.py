#!/usr/bin/env python3
"""Regenerate an own EF Core migration after main moved on with a migration of its own.

Run from the feature branch after merging the base into it:

    python3 scripts/regenerate_migration.py --name AddUserProfile [--base-ref origin/main]

Steps: back up and delete the migration pair, restore AppDbContextModelSnapshot.cs from the
base, run `dotnet tool restore`, `dotnet restore`, `dotnet ef migrations add` and
`dotnet format`, then compare the old and new migration (Up/Down file) without timestamps.
The Designer file is not compared because it carries the whole model, including the base's
newer migrations. Identical content prints MIGRATION IDENTICAL (exit 0); otherwise the diff
is printed and the exit code is 1. Command failures exit with 2.
"""
import argparse
import difflib
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

PROJECT = "src/Gainer.Infrastructure"
PROJECT_FILE = f"{PROJECT}/Gainer.Infrastructure.csproj"
MIGRATIONS_DIR = f"{PROJECT}/Persistence/Migrations"
SNAPSHOT = f"{MIGRATIONS_DIR}/AppDbContextModelSnapshot.cs"
TIMESTAMP = re.compile(r"\b\d{14}_")


class RegenerateError(Exception):
    """A precondition failed; nothing or only the reported step was changed."""


def migration_pattern(name):
    return re.compile(rf"\d{{14}}_{re.escape(name)}(\.Designer)?\.cs")


def migration_files(directory, name):
    """Return the migration pair for `name`, Up/Down file first, then the Designer."""
    pattern = migration_pattern(name)
    files = [path for path in Path(directory).iterdir() if pattern.fullmatch(path.name)]
    return sorted(files, key=lambda path: (path.name.endswith(".Designer.cs"), path.name))


def base_has_migration(run, base_ref, name):
    listing = run(["git", "ls-tree", "--name-only", base_ref, f"{MIGRATIONS_DIR}/"])
    pattern = migration_pattern(name)
    return any(pattern.fullmatch(Path(line).name) for line in listing.splitlines())


def without_timestamps(text):
    return TIMESTAMP.sub("", text)


def migration_diff(old_text, new_text):
    old_lines = without_timestamps(old_text).splitlines(keepends=True)
    new_lines = without_timestamps(new_text).splitlines(keepends=True)
    return list(difflib.unified_diff(old_lines, new_lines, "old migration", "new migration"))


def backup(files, name):
    target = Path(tempfile.mkdtemp(prefix=f"migration-{name}-"))
    for path in files:
        shutil.copy2(path, target / path.name)
    return target


def require_pair(files, name, when):
    if len(files) != 2:
        found = ", ".join(path.name for path in files) or "none"
        raise RegenerateError(f"expected one {name} migration and its Designer {when}, found: {found}")


def regenerate(repo, name, base_ref, run, out=None):
    out = out or sys.stdout
    repo = Path(repo)
    directory = repo / MIGRATIONS_DIR
    if base_has_migration(run, base_ref, name):
        raise RegenerateError(f"{base_ref} already contains a migration named {name}; nothing to regenerate")
    old_files = migration_files(directory, name)
    require_pair(old_files, name, "before regenerating")
    old_text = old_files[0].read_text(encoding="utf-8-sig")
    print(f"Backup of the old migration: {backup(old_files, name)}", file=out)
    for path in old_files:
        path.unlink()

    snapshot = run(["git", "show", f"{base_ref}:{SNAPSHOT}"])
    (repo / SNAPSHOT).write_text(snapshot, encoding="utf-8")
    run(["dotnet", "tool", "restore"])
    run(["dotnet", "restore", PROJECT])
    run(["dotnet", "ef", "migrations", "add", name, "--project", PROJECT, "--startup-project", PROJECT])

    new_files = migration_files(directory, name)
    require_pair(new_files, name, "after dotnet ef")
    relative = [str(path.relative_to(repo)) for path in new_files]
    run(["dotnet", "format", PROJECT_FILE, "--include", *relative, SNAPSHOT])

    diff = migration_diff(old_text, new_files[0].read_text(encoding="utf-8-sig"))
    if diff:
        out.writelines(diff)
        print(f"MIGRATION CHANGED: {relative[0]} differs from the old migration", file=out)
        return 1
    print(f"MIGRATION IDENTICAL: {relative[0]}", file=out)
    return 0


def command_runner(repo):
    def run(args):
        return subprocess.run(args, cwd=repo, check=True, text=True, capture_output=True).stdout
    return run


def repository_root():
    return subprocess.run(["git", "rev-parse", "--show-toplevel"], check=True, text=True,
                          capture_output=True).stdout.strip()


def main(argv=None, run_factory=command_runner, root=repository_root):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--name", required=True, help="migration name, e.g. AddUserProfile")
    parser.add_argument("--base-ref", default="origin/main", help="ref whose model snapshot is restored")
    args = parser.parse_args(argv)
    repo = root()
    try:
        return regenerate(repo, args.name, args.base_ref, run_factory(repo))
    except RegenerateError as error:
        print(f"error: {error}", file=sys.stderr)
    except subprocess.CalledProcessError as error:
        print(f"error: {' '.join(error.cmd)} failed\n{error.stdout or ''}{error.stderr or ''}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
