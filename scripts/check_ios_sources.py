#!/usr/bin/env python3
"""Fail when a Swift file of the iOS app is not compiled or contains an empty function.

The Xcode project does not sync folders, so a new Swift file that is not registered compiles
nowhere and only shows up as a missing symbol in the macOS CI. Linux cannot build iOS code,
so this check runs early on Linux:

    python3 scripts/check_ios_sources.py

It also reports every `func` whose body holds only whitespace, as Sonar swift:S1186 does. A comment
in the body is enough. Generated `*.g.swift` files are skipped, as in sonar.exclusions.

Exit 0 when every file is registered and no function is empty, 1 with the list of findings otherwise.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
IOS = ROOT / "apps/mobile/ios"
PROJECT = IOS / "Runner.xcodeproj/project.pbxproj"
IGNORED = {"Pods", ".symlinks", "Flutter", "build", "DerivedData"}
SOURCES_PHASE = "isa = PBXSourcesBuildPhase;"
ENTRY_SUFFIX = ".swift in Sources */"
GENERATED_SUFFIX = ".g.swift"
# Comments and strings are consumed whole, so brackets and the word func inside them do not count.
COMMENT_OR_STRING = (r"//[^\n]*", r"/\*[\s\S]*?\*/", r'"""[\s\S]*?"""', r'"(?:\\.|[^"\\\n])*"')
TOKEN = re.compile("|".join((*COMMENT_OR_STRING, r"\bfunc\b", r"[(){}]")))
EMPTY_BODY = re.compile(r"\{\s*\}")


def swift_files(ios_root):
    return sorted(
        path for path in ios_root.rglob("*.swift") if not IGNORED.intersection(path.relative_to(ios_root).parts)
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


def empty_function_lines(text):
    """Lines of the opening braces; braces inside the parameter list are default closures."""
    lines = []
    in_signature = False
    depth = 0
    for token in TOKEN.finditer(text):
        kind = token[0]
        if kind == "func":
            in_signature = True
            depth = 0
        elif not in_signature:
            continue
        elif kind == "(":
            depth += 1
        elif kind == ")":
            depth -= 1
        elif depth == 0 and kind in "{}":
            in_signature = False
            if EMPTY_BODY.match(text, token.start()):
                lines.append(text.count("\n", 0, token.start()) + 1)
    return lines


def empty_functions(ios_root):
    return [
        (path, line)
        for path in swift_files(ios_root)
        if not path.name.endswith(GENERATED_SUFFIX)
        for line in empty_function_lines(path.read_text(encoding="utf-8"))
    ]


def main():
    missing = missing_sources(IOS, PROJECT.read_text(encoding="utf-8"))
    for path in missing:
        print(f"{path.relative_to(ROOT)}: not in a Sources build phase of {PROJECT.relative_to(ROOT)}")
    if missing:
        print("Add PBXBuildFile, PBXFileReference, group entry and Sources phase entry in Xcode or by hand.")
    empty = empty_functions(IOS)
    for path, line in empty:
        print(f"{path.relative_to(ROOT)}:{line}: empty function (Sonar swift:S1186)")
    if empty:
        print("Say in a comment inside the body why the function is empty, or implement it.")
    return 1 if missing or empty else 0


if __name__ == "__main__":
    sys.exit(main())
