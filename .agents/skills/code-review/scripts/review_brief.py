#!/usr/bin/env python3
"""Print the Markdown brief for one independent code-review round.

Resolves base and head over stdin (never as git arguments); base is replaced by the merge base of base
and head, so a branch behind its base lists only its own changes. Lists the changed files, matches the
`paths:` globs of every `.agents/instructions/*.instructions.md` against them and prints the fixed
parts of the brief from code-review/SKILL.md, steps 4 and 6. Copies paths only, never rule texts.
No network and no `gh`. Exit 1 with a message on stderr for an unknown revision, a forbidden
`--prior` path, base and head without a common ancestor or another git error.
"""

import argparse
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

SHA = re.compile(r"[0-9a-f]{40}")
INSTRUCTIONS_DIR = ".agents/instructions"
ALWAYS_REQUIRED = ("code-review.instructions.md", "security.instructions.md")
ENTRY_FILES = ("CLAUDE.md", ".claude/CLAUDE.md", "AGENTS.md")
OPENSPEC_CLI = "tools/openspec/node_modules/.bin/openspec"
SUMMARY_LIMITS = {"medium": "höchstens 5 Befunde", "low": "höchstens 3 Befunde", "high": "ohne eigene Grenze"}
MISSING = "fehlt (geprüft)"
RULES_INTRO = (
    "Lies jeden Pfad selbst, etwa mit `cat <pfad>`, auch wenn Regeln bereits automatisch geladen sind. "
    f"`code-review.instructions.md` wird nie automatisch geladen. Alle Pfade ohne den Vermerk „{MISSING}“ "
    "existieren im Repository, aus dem dieser Brief erzeugt wurde; meldest du einen als fehlend, belege "
    "das mit `git ls-files <pfad>`. Bestätige im Bericht je Pfad einzeln, dass du die Datei gelesen und "
    "ihre Regeln auf den Review-Scope angewendet hast; ein pauschales „Regeln berücksichtigt“ genügt nicht."
)
LIST_ITEM = re.compile(r"\s*-\s+(\S.*)")
KEY = re.compile(r"[A-Za-z_][\w-]*:")
PATHS_KEY = re.compile(r"paths:(.*)")


class BriefError(Exception):
    pass


def git(cwd, *args):
    result = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, timeout=120, check=False)
    if result.returncode != 0:
        raise BriefError(f"git {args[0]} failed: {result.stderr.strip()[:500]}")
    return result.stdout


def resolve_commit(cwd, revision):
    """Resolve the user-supplied revision over stdin, so it never becomes a git argument."""
    result = subprocess.run(
        ["git", "cat-file", "--batch-check=%(objectname) %(objecttype)"],
        cwd=cwd,
        input=f"{revision}^{{commit}}\n",
        capture_output=True,
        text=True,
        timeout=120,
        check=False,
    )
    fields = result.stdout.split()
    if result.returncode != 0 or len(fields) != 2 or fields[1] != "commit" or not SHA.fullmatch(fields[0]):
        raise BriefError(f"unknown revision {revision!r}")
    return fields[0]


def changed_files(root, base, head, *options):
    """Name both sides of a move (--no-renames); -z keeps every path verbatim, without git's quoting."""
    output = git(root, "diff", "--name-only", "-z", "--no-renames", *options, base, head)
    return [path for path in output.split("\0") if path]


def safe_path(path):
    """Only read files below the working directory or the system temp directory (Sonar S8707)."""
    resolved = os.path.realpath(path)
    bases = list(dict.fromkeys([os.path.realpath(os.getcwd()), os.path.realpath(tempfile.gettempdir())]))
    for base in bases:
        if resolved == base or resolved.startswith(base + os.sep):
            return resolved
    raise BriefError(f"path {path!r} is outside the working and temp directories (allowed: {', '.join(bases)})")


def read_prior(path):
    try:
        with open(safe_path(path), encoding="utf-8") as handle:
            return handle.read()
    except OSError as error:
        raise BriefError(f"cannot read --prior {path!r}: {error.strerror}") from error


def glob_regex(pattern):
    parts = re.split(r"(\*\*/|\*\*|\*)", pattern)
    wildcards = {"**/": "(?:.*/)?", "**": ".*", "*": "[^/]*"}
    return re.compile("".join(wildcards.get(part, re.escape(part)) for part in parts) + "$")


def frontmatter_block(text):
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return []
    for index, line in enumerate(lines[1:], start=1):
        if line.strip() == "---":
            return lines[1:index]
    return []


def inline_globs(value):
    """Split a YAML inline list `["a", 'b']`; globs containing a comma are not supported."""
    if not (value.startswith("[") and value.endswith("]")):
        raise BriefError(f"unsupported paths: value {value!r}")
    return [glob for part in value[1:-1].split(",") if (glob := part.strip().strip("\"'"))]


def frontmatter_paths(text):
    """Return the `paths:` globs of the frontmatter (block or inline list), or None when the key is missing."""
    globs: list[str] | None = None
    for line in frontmatter_block(text):
        if globs is None:
            key = PATHS_KEY.fullmatch(line.strip())
            if key and key.group(1).strip():
                return inline_globs(key.group(1).strip())
            if key:
                globs = []
            continue
        item = LIST_ITEM.fullmatch(line)
        if item:
            globs.append(item.group(1).strip().strip("\"'"))
        elif KEY.match(line):
            break
    return globs


def required_instructions(root, changed):
    """Instructions without `paths:` always apply; the others when a glob matches a changed file."""
    required = []
    for instruction in sorted((Path(root) / INSTRUCTIONS_DIR).glob("*.instructions.md")):
        try:
            globs = frontmatter_paths(instruction.read_text(encoding="utf-8"))
        except BriefError as error:
            raise BriefError(f"{error} in {instruction.name}") from error
        always = instruction.name in ALWAYS_REQUIRED or globs is None
        if always or any(glob_regex(glob).match(path) for glob in globs for path in changed):
            required.append(f"{INSTRUCTIONS_DIR}/{instruction.name}")
    return required


def goal_section(args, base, head):
    lines = ["# Review-Brief", "", "## Ziel", "", f"- Basis: `{base}`", f"- Head: `{head}`"]
    if args.issue:
        lines.append(f"- Issue: #{args.issue}")
    lines.append(
        f"- Level: {args.level}, in der Zusammenfassung {SUMMARY_LIMITS[args.level]}. Die Grenze gilt "
        "nur für die Zusammenfassung, nie für Diff-Abdeckung oder weitere Merge-Blocker."
    )
    return lines


def scope_section(base, head, changed, deleted):
    lines = [
        "",
        "## Review-Scope",
        "",
        f"Lies den vollständigen Diff `git diff {base} {head}`, auch in Folgerunden; Befunde nur im Review-Scope.",
        f"Lies jede Datei der Dateiliste am Head `{head}`, auch wenn sie seit einer Vorrunde unverändert ist. "
        "Ein Schwerpunkt oder die Abdeckung einer Vorrunde an einem anderen Head ersetzt das nicht.",
        "",
        "Dateiliste:",
        "",
    ]
    lines.extend(
        f"- `{path}` (am Head gelöscht, nur im Diff prüfen)" if path in deleted else f"- `{path}`" for path in changed
    )
    return lines


def rules_section(root, required):
    lines = ["", "## Pflichtpfade", "", RULES_INTRO, ""]
    lines.extend(f"- `{path}`" for path in required)
    for path in ENTRY_FILES:
        state = "vorhanden" if (Path(root) / path).is_file() else MISSING
        lines.append(f"- `{path}`: {state}")
    return lines


def tooling_section():
    return [
        "",
        "## Werkzeuge",
        "",
        f"- OpenSpec: einmal pro Worktree `npm ci --ignore-scripts --prefix tools/openspec`, dann `{OPENSPEC_CLI}` "
        "statt `openspec`. „Nicht verfügbar“ ist kein Grund, die Spec-Prüfung auszulassen.",
        "- graphify: Meldet der Sessionstart einen Hintergrundaufbau, zuerst "
        "`python3 .agents/hooks/graphify_session_start.py --wait` statt eines parallelen `graphify update .`. "
        "Fehlt `graphify-out/graph.json` sonst, zuerst `graphify update .`; danach `graphify query "
        '"<frage>"` vor grep oder dem Lesen von Quelldateien. Reine Markdown-Fragen (Instructions, Skills, '
        "Specs) gehen ohne `graphify query` direkt per `git grep`, weil der Graph code-only ist.",
    ]


def report_section(head):
    return [
        "",
        "## Berichtsformat",
        "",
        "- Provider und Modell, Task- oder Subagent-ID",
        f"- Geprüfte Head-SHA (`{head}`)",
        f"- Diff-Abdeckung: je Datei der Dateiliste „gelesen am Head `{head}`“ oder die Lücke",
        "- Je Pflichtpfad: gelesen und angewendet, oder die Lücke",
        "- Verbleibende Lücken",
        "- Priorisierte bestätigte Befunde mit Datei, Zeile und Auslöser",
        "- Keine Codeänderungen und keine öffentlichen Kommentare",
    ]


def build_brief(args, root, base, head, changed, prior, deleted=()):
    lines = goal_section(args, base, head)
    lines += scope_section(base, head, changed, set(deleted))
    lines += rules_section(root, required_instructions(root, changed))
    lines += tooling_section()
    lines += report_section(head)
    if prior is not None:
        lines += ["", "## Bisherige Befunde und Antworten", "", prior.rstrip("\n")]
    return "\n".join(lines) + "\n"


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--base", required=True, help="base revision of the review diff")
    parser.add_argument("--head", required=True, help="head revision under review")
    parser.add_argument("--level", required=True, choices=sorted(SUMMARY_LIMITS))
    parser.add_argument("--issue", type=int, help="issue number")
    parser.add_argument("--prior", help="file with prior findings and answers, below the working or temp directory")
    return parser.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    try:
        prior = read_prior(args.prior) if args.prior else None
        root = git(os.getcwd(), "rev-parse", "--show-toplevel").strip()
        base = resolve_commit(root, args.base)
        head = resolve_commit(root, args.head)
        base = git(root, "merge-base", base, head).strip()
        changed = changed_files(root, base, head)
        deleted = changed_files(root, base, head, "--diff-filter=D")
        brief = build_brief(args, root, base, head, changed, prior, deleted)
    except BriefError as error:
        print(f"review_brief: {error}", file=sys.stderr)
        return 1
    sys.stdout.write(brief)
    return 0


if __name__ == "__main__":
    sys.exit(main())
