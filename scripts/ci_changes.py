#!/usr/bin/env python3
"""Which CI jobs a change needs.

  git diff --name-only <base> HEAD | scripts/ci_changes.py
  scripts/ci_changes.py --all

Reads changed paths from stdin and prints backend=, mobile=, native=, backup=
and formal= lines for $GITHUB_OUTPUT (ci.yml, job changes). A path no rule names
counts as backend, so a new directory is built, tested and analysed until a
rule says it needs nothing. A change to the CI definition runs everything.
"""

import argparse
import sys
from collections.abc import Iterable

AREAS = ("backend", "mobile", "native", "backup", "formal")
CI_DEFINITION = (".github/workflows/ci.yml", ".github/workflows/mobile.yml", "scripts/ci_changes.py")
# Neither the .NET build, its tests, the images nor the Sonar backend project read these. Markdown under
# src/ (MCP skills) and tests/ (skill evals) is read by backend tests, so only Markdown elsewhere is left out.
NOT_BACKEND = ("apps/mobile/", "openspec/", "tools/dart-", "formal/")
# Under tools/openspec/ only the npm manifests: Sonar analyses the wrapper tools/openspec/openspec.sh.
NOT_BACKEND_FILES = ("tools/openspec/package.json", "tools/openspec/package-lock.json")
BACKEND_MARKDOWN = ("src/", "tests/")
MOBILE = (
    "apps/mobile/",
    "tools/dart-",
    "contracts/",
    ".github/actions/setup-flutter-linux/",
    "scripts/Verify-Mobile.ps1",
    "scripts/check_ios_sources.py",
    "scripts/check_dart_cognitive_complexity.py",
)
# iOS build and XCTest: Swift sources, Pigeon bindings, plugins and the pinned toolchain.
NATIVE = (
    "apps/mobile/ios/",
    "apps/mobile/pigeons/",
    "apps/mobile/pubspec.yaml",
    "apps/mobile/pubspec.lock",
    "apps/mobile/tool/toolchain.json",
    "scripts/Verify-Mobile.ps1",
    "scripts/check_ios_sources.py",
)
# Restore checks and drill rows depend on the schema; the pre-migration check lives in the migrator.
BACKUP = (
    "deploy/",
    "src/Gainer.Migrator/",
    "src/Gainer.Infrastructure/Persistence/Migrations/",
    "src/Gainer.Infrastructure/Persistence/PendingMigrationCheck.cs",
    "scripts/Test-BackupRestoreDrill.sh",
    "scripts/Test-DeployReleasePreMigration.sh",
)
# The TLA+ model reads no code, so only the model and its runner trigger TLC.
FORMAL = ("formal/", "scripts/check_tla.sh")


def is_backend(path: str) -> bool:
    if path.startswith(NOT_BACKEND) or path in NOT_BACKEND_FILES:
        return False
    return not path.endswith(".md") or path.startswith(BACKEND_MARKDOWN)


def areas(lines: Iterable[str]) -> set[str]:
    paths = [line.strip() for line in lines if line.strip()]
    if any(path in CI_DEFINITION for path in paths):
        return set(AREAS)
    found = set()
    for path in paths:
        if is_backend(path):
            found.add("backend")
        if path.startswith(MOBILE):
            found.add("mobile")
        if path.startswith(NATIVE):
            found.update(("mobile", "native"))
        if path.startswith(BACKUP):
            found.add("backup")
        if path.startswith(FORMAL):
            found.add("formal")
    return found


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--all", action="store_true", help="the diff is unknown: schedule, dispatch, new branch")
    args = parser.parse_args(argv)
    found = set(AREAS) if args.all else areas(sys.stdin)
    for area in AREAS:
        print(f"{area}={str(area in found).lower()}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
