#!/usr/bin/env python3
"""Print the Markdown brief for one independent code-review round.

Resolves base and head over stdin (never as git arguments); base is replaced by the merge base of base
and head, so a branch behind its base lists only its own changes. Lists the changed files, matches the
`paths:` globs of every `.agents/instructions/*.instructions.md` against them and prints the fixed
parts of the brief from code-review/SKILL.md, steps 4 and 6. Copies paths only, never rule texts.
With `--merge-of <prior-head>` (requires `--prior`) a head that merges the base into a fully reviewed
prior head gets a merge recheck: the scope shrinks to the files the merge can have changed, or the brief
names the violated precondition and asks for a full round.
No network and no `gh`. Exit 1 with a message on stderr for an unknown revision, a forbidden
`--prior` path, `--merge-of` without `--prior`, base and head without a common ancestor or another git
error.
"""

import argparse
import os
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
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
NO_RENAMES = "--no-renames"
MAIN_CHANGED = "von main geändert, lesen und anwenden"
PRIOR_COVERED = "Abdeckung aus Vor-Head übernommen"
REASONS = "a = Remerge-Diff, b = auch von main geändert, c = andere PR-Änderung"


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
    return changed_files_of(git(root, "diff", "--name-only", "-z", NO_RENAMES, *options, base, head))


@dataclass
class MergeCheck:
    """Result of `--merge-of`: either a reason for the full round or the delta of the merge recheck."""

    prior_head: str
    old_base: str = ""
    reason: str | None = None
    main_changed: list[str] = field(default_factory=list)
    delta: dict[str, list[str]] = field(default_factory=dict)


def parents(root, commit):
    return git(root, "rev-list", "--parents", "-n", "1", commit).split()[1:]


def merge_precondition(root, base, head, prior_head):
    head_parents = parents(root, head)
    if len(head_parents) != 2:
        return "Head ist kein Merge-Commit mit zwei Eltern"
    if head_parents[0] != prior_head:
        return "erster Elternteil ist nicht der Vor-Head"
    if head_parents[1] != base:
        return "zweiter Elternteil ist nicht die Basis (kein Merge von main)"
    return None


def blob_pairs(root, old, new):
    """Map each changed path to its (old blob, new blob); -z keeps paths verbatim."""
    fields = git(root, "diff", "--raw", "-z", "--no-abbrev", NO_RENAMES, old, new).split("\0")
    return {fields[i + 1]: tuple(fields[i].split()[2:4]) for i in range(0, len(fields) - 1, 2)}


def binary_paths(root, old, new):
    records = git(root, "diff", "--numstat", "-z", NO_RENAMES, old, new).split("\0")
    return {parts[2] for record in records if len(parts := record.split("\t", 2)) == 3 and parts[:2] == ["-", "-"]}


def change_lines(root, old, new, path):
    """The +/- lines of the file's change without header and hunk lines, so shifted context does not count."""
    output = git(root, "--literal-pathspecs", "diff", "-U0", NO_RENAMES, "--no-ext-diff", old, new, "--", path)
    lines = output.splitlines()
    hunks = next((index for index, line in enumerate(lines) if line.startswith("@@")), len(lines))
    return [line for line in lines[hunks:] if not line.startswith("@@")]


def other_change(root, sides, path):
    """(c): the PR change of path differs between old base..prior head and new base..head."""
    (old_base, prior_head, pairs_before, binary_before), (base, head, pairs_after, binary_after) = sides
    if pairs_before.get(path) == pairs_after.get(path):
        return False
    if path in binary_before or path in binary_after:
        return True
    return change_lines(root, old_base, prior_head, path) != change_lines(root, base, head, path)


def delta_scope(root, base, head, check, changed):
    remerged = set(changed_files_of(git(root, "show", "--remerge-diff", "--format=", "--name-only", "-z", head)))
    main_changed = set(check.main_changed)
    sides = tuple(
        (old, new, blob_pairs(root, old, new), binary_paths(root, old, new))
        for old, new in ((check.old_base, check.prior_head), (base, head))
    )
    delta = {}
    for path in changed:
        flags = (path in remerged, path in main_changed, other_change(root, sides, path))
        reasons = [name for name, flag in zip("abc", flags, strict=True) if flag]
        if reasons:
            delta[path] = reasons
    return delta


def check_merge(root, base, head, prior_head, changed):
    check = MergeCheck(prior_head)
    check.reason = merge_precondition(root, base, head, prior_head)
    if check.reason is not None:
        return check
    check.old_base = git(root, "merge-base", base, prior_head).strip()
    if changed_files(root, check.old_base, prior_head) != changed:
        check.reason = "Dateiliste weicht von der des Vor-Heads ab"
        return check
    check.main_changed = changed_files(root, check.old_base, base)
    check.delta = delta_scope(root, base, head, check, changed)
    return check


def changed_files_of(output):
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


def merge_section(base, head, check):
    lines = [
        "",
        "## Merge-Nachprüfung",
        "",
        f"Der Head `{head}` ist ein Merge von main in den vollständig geprüften Vor-Head `{check.prior_head}`. "
        "Diese Runde übernimmt dessen Abdeckung samt Task- oder Subagent-ID (siehe „Bisherige Befunde und "
        "Antworten“; ein selbst per Merge-Nachprüfung belegter Vor-Head gilt als vollständig geprüft) und prüft "
        "nur, was der Merge geändert haben kann.",
        "",
        f"- Vor-Head: `{check.prior_head}`",
        f"- Alte Basis: `{check.old_base}`",
        f"- Neue Basis: `{base}`",
        "- Prüfungen: zwei Eltern (Vor-Head, neue Basis) und gleiche Dateiliste erfüllt",
        f"- Delta-Scope: {delta_count(check.delta)}",
        "",
        f"Von main geänderte Dateien (`git diff {check.old_base} {base}`):",
        "",
    ]
    lines.extend(f"- `{path}`" for path in check.main_changed or ["(keine)"])
    if check.delta:
        lines += ["", f"Delta-Scope ({REASONS}):", ""]
        lines.extend(f"- `{path}` ({', '.join(reasons)})" for path, reasons in check.delta.items())
    lines += [
        "",
        "Auftrag:",
        "",
        f"1. Lies die als „{MAIN_CHANGED}“ markierten Pflichtpfade und wende sie auf den PR-Diff "
        f"`git diff {base} {head}` an.",
        "2. Prüfe für von main geänderte Code-Dateien, ob der PR-Diff deren geänderte Symbole nutzt "
        "(`graphify query`, `git grep`), und prüfe diese Stellen wie in einer normalen Runde.",
        f"3. Prüfe `git show --remerge-diff {head}` (Konfliktauflösung und Zusatzänderungen im Merge-Commit)"
        + (f"; lies jede Datei des Delta-Scopes am Head `{head}`." if check.delta else "."),
        "4. Lies den unveränderten PR-Diff der übrigen Dateien nicht erneut; deren Abdeckung gilt aus dem "
        "Vor-Head. Befunde nur im Delta-Scope und an den Stellen aus 1 und 2.",
    ]
    return lines


def delta_count(delta):
    if not delta:
        return "leer"
    return "1 Datei" if len(delta) == 1 else f"{len(delta)} Dateien"


def fallback_section(check):
    return [
        "",
        f"## Merge-Nachprüfung nicht möglich: {check.reason}",
        "",
        f"Volle Runde: Die Abdeckung des Vor-Heads `{check.prior_head}` gilt nicht; prüfe nach dem Review-Scope.",
    ]


def rules_section(root, required, main_changed=None):
    """main_changed is the set of files main changed in a merge recheck; None outside of it."""
    intro = [RULES_INTRO, ""]
    if main_changed is not None:
        intro[1:1] = [
            "",
            f"Merge-Nachprüfung: Bestätige je Pfad mit Vermerk „{MAIN_CHANGED}“; die Pfade mit Vermerk "
            f"„{PRIOR_COVERED}“ gelten aus dem Vor-Head.",
        ]

    def mark(path):
        if main_changed is None:
            return ""
        return f" ({MAIN_CHANGED})" if path in main_changed else f" ({PRIOR_COVERED})"

    lines = ["", "## Pflichtpfade", "", *intro]
    lines.extend(f"- `{path}`{mark(path)}" for path in required)
    for path in ENTRY_FILES:
        state = "vorhanden" if (Path(root) / path).is_file() else MISSING
        lines.append(f"- `{path}`: {state}{mark(path) if state != MISSING else ''}")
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


def report_section(head, check=None):
    if check is None:
        coverage = [
            f"- Diff-Abdeckung: je Datei der Dateiliste „gelesen am Head `{head}`“ oder die Lücke",
            "- Je Pflichtpfad: gelesen und angewendet, oder die Lücke",
        ]
    else:
        coverage = [
            f"- Übernommene Abdeckung: Task- oder Subagent-ID der Runde am Vor-Head `{check.prior_head}` "
            "(bei einer Kette alle IDs)",
            f"- Delta-Abdeckung: je Datei des Delta-Scopes „gelesen am Head `{head}`“ oder die Lücke"
            if check.delta
            else "- Delta-Abdeckung: Delta-Scope leer, Remerge-Diff geprüft",
            f"- Je Pflichtpfad mit Vermerk „{MAIN_CHANGED}“: gelesen und angewendet, oder die Lücke",
            "- Nutzung von main geänderter Symbole im PR-Diff: Fundstellen oder „keine“",
        ]
    return [
        "",
        "## Berichtsformat",
        "",
        "- Provider und Modell, Task- oder Subagent-ID",
        f"- Geprüfte Head-SHA (`{head}`)",
        *coverage,
        "- Verbleibende Lücken",
        "- Priorisierte bestätigte Befunde mit Datei, Zeile und Auslöser",
        "- Keine Codeänderungen und keine öffentlichen Kommentare",
    ]


def build_brief(args, root, base, head, changed, prior, deleted=(), check=None):
    recheck = check if check is not None and check.reason is None else None
    lines = goal_section(args, base, head)
    if recheck is not None:
        lines += merge_section(base, head, recheck)
    else:
        lines += fallback_section(check) if check is not None else []
        lines += scope_section(base, head, changed, set(deleted))
    main_changed = set(recheck.main_changed) if recheck is not None else None
    lines += rules_section(root, required_instructions(root, changed), main_changed)
    lines += tooling_section()
    lines += report_section(head, recheck)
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
    parser.add_argument("--merge-of", help="fully reviewed prior head that the head merges main into (needs --prior)")
    return parser.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    try:
        if args.merge_of and not args.prior:
            raise BriefError("--merge-of requires --prior with the findings and task ID of the prior head")
        prior = read_prior(args.prior) if args.prior else None
        root = git(os.getcwd(), "rev-parse", "--show-toplevel").strip()
        base = resolve_commit(root, args.base)
        head = resolve_commit(root, args.head)
        base = git(root, "merge-base", base, head).strip()
        changed = changed_files(root, base, head)
        deleted = changed_files(root, base, head, "--diff-filter=D")
        check = None
        if args.merge_of:
            check = check_merge(root, base, head, resolve_commit(root, args.merge_of), changed)
        brief = build_brief(args, root, base, head, changed, prior, deleted, check)
    except BriefError as error:
        print(f"review_brief: {error}", file=sys.stderr)
        return 1
    sys.stdout.write(brief)
    return 0


if __name__ == "__main__":
    sys.exit(main())
