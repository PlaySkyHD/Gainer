"""Merges the LCOV reports of sharded `flutter test --coverage` runs into one report.

Each shard reports the files its tests load. The merged report lists every file once with
the hit counts of all shards added up, so a line counts as covered when any shard ran it.
That matches one unsharded run. Other record types than lines fail the merge instead of
being dropped silently.

Usage: python3 tool/merge_lcov.py --output coverage/lcov.info shard-1.info shard-2.info …
"""

import argparse
import pathlib
import sys

SOURCE_FILE = "SF:"
LINE_DATA = "DA:"
LINE_SUMMARIES = ("LF:", "LH:")
END_OF_RECORD = "end_of_record"


class LcovError(ValueError):
    pass


def _add_line(lines: dict[int, int], data: str, origin: str) -> None:
    fields = data.split(",")
    if len(fields) < 2 or not fields[0].isdigit() or not fields[1].isdigit():
        raise LcovError(f"{origin}: invalid line record 'DA:{data}'")
    number, hits = int(fields[0]), int(fields[1])
    lines[number] = lines.get(number, 0) + hits


def _read_line(merged, current, line: str, origin: str):
    if line.startswith(SOURCE_FILE):
        if current is not None:
            raise LcovError(f"{origin}: SF before end_of_record")
        return merged.setdefault(line[len(SOURCE_FILE) :], {})
    if line == END_OF_RECORD:
        if current is None:
            raise LcovError(f"{origin}: end_of_record without SF")
        return None
    if current is None:
        raise LcovError(f"{origin}: record outside a source file: '{line}'")
    if line.startswith(LINE_DATA):
        _add_line(current, line[len(LINE_DATA) :], origin)
    elif not line.startswith(LINE_SUMMARIES):
        raise LcovError(f"{origin}: unsupported record '{line}'")
    return current


def merge(reports: list[str]) -> dict[str, dict[int, int]]:
    """Adds up the line hits per source file across the given LCOV texts."""
    merged: dict[str, dict[int, int]] = {}
    for index, report in enumerate(reports, start=1):
        current = None
        for number, raw in enumerate(report.splitlines(), start=1):
            line = raw.strip()
            if line:
                current = _read_line(merged, current, line, f"report {index}, line {number}")
        if current is not None:
            raise LcovError(f"report {index}: missing end_of_record")
    return merged


def render(merged: dict[str, dict[int, int]]) -> str:
    out: list[str] = []
    for source in sorted(merged):
        lines = merged[source]
        out.append(f"{SOURCE_FILE}{source}")
        out.extend(f"{LINE_DATA}{number},{hits}" for number, hits in sorted(lines.items()))
        out.append(f"LF:{len(lines)}")
        out.append(f"LH:{sum(1 for hits in lines.values() if hits > 0)}")
        out.append(END_OF_RECORD)
    return "\n".join(out) + "\n" if out else ""


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True)
    parser.add_argument("reports", nargs="+")
    args = parser.parse_args(argv)
    try:
        merged = merge([pathlib.Path(path).read_text(encoding="utf-8") for path in args.reports])
    except (OSError, LcovError) as error:
        print(f"LCOV merge failed: {error}", file=sys.stderr)
        return 1
    if not merged:
        print("LCOV merge failed: the reports contain no source files.", file=sys.stderr)
        return 1
    output = pathlib.Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(render(merged), encoding="utf-8")
    print(f"Merged {len(args.reports)} reports into {len(merged)} source files: {output}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
