"""Move one requirement with its scenarios behind another one in the same OpenSpec main spec (#1344).

  python3 scripts/move_spec_requirement.py <capability> --move '<Name>' --after '<Name>'

Changes only openspec/specs/<capability>/spec.md below the working directory. A block reaches from
"### Requirement: <Name>" to the next heading of level 2 or 3 or the end of the file; headings in
code blocks do not count. The block ends up directly behind the target and its scenarios with one
blank line before and after it, and the file ends with one newline. All other content stays as is.

Exit codes: 0 moved or already there, 1 nothing written (missing file, missing, ambiguous or equal
names, invalid arguments).
"""

import argparse
import os
import re
import sys

SPECS = os.path.join("openspec", "specs")
# Headings as in Markdown and as the OpenSpec CLI reads them (requirement-blocks.js).
REQUIREMENT = re.compile(r"^ {0,3}###\s*Requirement:(.*)", re.IGNORECASE)
HEADING = re.compile(r"^ {0,3}#{2,3}(?:\s|$)")
FENCE = 3


class Parser(argparse.ArgumentParser):
    """Raise on invalid arguments instead of exiting with 2, so main reports them with exit 1."""

    def error(self, message):
        raise ValueError(message)


def spec_path(capability: str) -> str:
    """Only the main spec of a capability below the working directory (Sonar S8707)."""
    if not re.fullmatch(r"[a-z0-9-]+", capability):
        raise ValueError(f"Capability {capability!r}: nur Kleinbuchstaben, Ziffern und Bindestriche")
    # Not realpath(SPECS): a linked openspec/specs would make its outside target the allowed base.
    base = os.path.join(os.path.realpath(os.getcwd()), SPECS)
    resolved = os.path.realpath(os.path.join(base, capability, "spec.md"))
    if not resolved.startswith(base + os.sep):
        raise ValueError(f"Capability {capability!r} liegt nicht unter {SPECS} im Arbeitsverzeichnis")
    return resolved


def fence_after(line: str, fence: int) -> int:
    """Length of the code fence that is open after this line, 0 outside a code block."""
    text = line.strip()
    rest = text.lstrip("`")
    ticks = len(text) - len(rest)
    if fence:
        return 0 if ticks >= fence and not rest else fence
    return ticks if ticks >= FENCE and "`" not in rest else 0


def requirement_name(line: str) -> str | None:
    match = REQUIREMENT.match(line)
    return match.group(1).strip() if match else None


def split_blocks(lines: list[str]) -> list[list[str]]:
    """Split before every heading of level 2 or 3; the first block holds the lines before them."""
    blocks: list[list[str]] = [[]]
    fence = 0
    for line in lines:
        if not fence and (HEADING.match(line) or requirement_name(line) is not None):
            blocks.append([])
        blocks[-1].append(line)
        fence = fence_after(line, fence)
    return blocks


def find(blocks: list[list[str]], name: str) -> int:
    # The first block holds the lines before the first heading, never a requirement.
    found = [index for index, block in enumerate(blocks) if index and requirement_name(block[0]) == name]
    if not found:
        raise ValueError(f"Anforderung {name!r} fehlt")
    if len(found) > 1:
        raise ValueError(f"Anforderung {name!r} kommt {len(found)}-mal vor")
    return found[0]


def trimmed(block: list[str]) -> list[str]:
    """The block without blank lines at its end, closed by one newline."""
    end = len(block)
    while end and not block[end - 1].strip():
        end -= 1
    return [*block[: end - 1], block[end - 1].rstrip("\r\n") + "\n"]


def moved(lines: list[str], name: str, after: str) -> list[str]:
    blocks = split_blocks(lines)
    source, target = find(blocks, name), find(blocks, after)
    if source == target + 1:
        return lines
    block = [*trimmed(blocks[source]), "\n"]
    blocks[target] = [*trimmed(blocks[target]), "\n", *block]
    del blocks[source]
    return trimmed([line for kept in blocks for line in kept])


def run(argv: list[str] | None) -> str:
    """Return an ASCII message without names, so printing it cannot fail after the file was written."""
    parser = Parser(description="Anforderung einer Hauptspec hinter eine andere verschieben.")
    parser.add_argument("capability", help="Ordner unter openspec/specs")
    parser.add_argument("--move", required=True, help="Name der Anforderung, die verschoben wird")
    parser.add_argument("--after", required=True, help="Name der Anforderung davor")
    args = parser.parse_args(argv)
    name, after = args.move.strip(), args.after.strip()
    if name == after:
        raise ValueError("--move und --after sind gleich")
    path = spec_path(args.capability)
    # newline="\n" keeps every line ending as it is.
    with open(path, encoding="utf-8", newline="\n") as handle:
        lines = handle.readlines()
    result = moved(lines, name, after)
    if result == lines:
        return "Steht schon dort."
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.writelines(result)
    return "Verschoben."


def main(argv: list[str] | None = None) -> int:
    try:
        print(run(argv))
    except (OSError, ValueError) as error:
        print(f"move_spec_requirement.py: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
