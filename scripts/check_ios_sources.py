#!/usr/bin/env python3
"""Fail when a Swift file of the iOS app is missing from the Sources phase of project.pbxproj.

The Xcode project does not sync folders, so a new Swift file that is not registered compiles
nowhere and only shows up as a missing symbol in the macOS CI. Linux cannot build iOS code,
so this check runs early on Linux:

    python3 scripts/check_ios_sources.py

Exit 0 when every file is registered, 1 with the list of missing files otherwise.
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
IOS = ROOT / "apps/mobile/ios"
PROJECT = IOS / "Runner.xcodeproj/project.pbxproj"
IGNORED = {"Pods", ".symlinks", "Flutter", "build", "DerivedData"}
SOURCES_PHASE = "isa = PBXSourcesBuildPhase;"
ENTRY_SUFFIX = ".swift in Sources */"


def swift_files(ios_root):
    return sorted(
        path for path in ios_root.rglob("*.swift")
        if not IGNORED.intersection(path.relative_to(ios_root).parts)
    )


def compiled_names(project_text):
    """Names in the files lists of Sources phases; PBXBuildFile lines carry the same comment."""
    names = set()
    for phase in project_text.split(SOURCES_PHASE)[1:]:
        files = phase.split("files = (", 1)[-1].split(");", 1)[0]
        for line in files.splitlines():
            entry = line.strip().rstrip(",")
            if entry.endswith(ENTRY_SUFFIX) and "/* " in entry:
                names.add(entry.split("/* ", 1)[1][: -len(" in Sources */")])
    return names


def missing_sources(ios_root, project_text):
    compiled = compiled_names(project_text)
    return [path for path in swift_files(ios_root) if path.name not in compiled]


def main():
    missing = missing_sources(IOS, PROJECT.read_text(encoding="utf-8"))
    for path in missing:
        print(f"{path.relative_to(ROOT)}: not in a Sources build phase of {PROJECT.relative_to(ROOT)}")
    if missing:
        print("Add PBXBuildFile, PBXFileReference, group entry and Sources phase entry in Xcode or by hand.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
