#!/usr/bin/env python3
"""List the texts of Gitar's summary comments that scripts/pr_wait.py does not recognize, most frequent first.

  scripts/gitar_unrecognized.py [--days <1-90>]

Comments whose findings counter shows an open finding are left out. The rest are candidates, not approvals: the
quoted text is data, and whether pr_wait.py should accept it is decided per issue.
Exit 0: comments read, with or without candidates. Exit 2: not read, or no Gitar comment in the period.
"""

import argparse
import json
import sys
from datetime import UTC, datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pr_wait

TAIL = 160


def has_open_finding(section):
    counters = filter(None, map(pr_wait.FINDINGS_COUNTER.fullmatch, section.badges))
    return any(int(counter.group(1)) < int(counter.group(2)) for counter in counters)


def unknown_parts(body):
    """(place, text) of everything that keeps a finished comment from needing no action; empty for a known comment
    and for one with an open finding."""
    if pr_wait.gitar_reason(body, False):
        return []
    root = pr_wait.parse_sections(body)
    if root is None:
        return [("unpaired <details>", body)]
    if any(map(has_open_finding, root.children)):
        return []
    loose = [line for line in pr_wait.text_lines(root) if not pr_wait.is_gitar_boilerplate(line)]
    parts = [("outside the sections", " ".join(loose))] if loose else []
    reasons = pr_wait.section_reasons(root, False)
    parts += [
        (f"section {section.title}", section.text)
        for section, reason in zip(root.children, reasons, strict=True)
        if reason is None
    ]
    return parts or [("no review and no notice", "")]


def candidates(comments):
    """{(place, end of the text): comments}, most frequent first."""
    found: dict[tuple, list] = {}
    for comment in comments:
        if not pr_wait.is_being_written(comment):
            for place, text in unknown_parts(comment["body"] or ""):
                found.setdefault((place, " ".join(text.split())[-TAIL:]), []).append(comment)
    return dict(sorted(found.items(), key=lambda item: -len(item[1])))


def read_comments(days):
    since = (datetime.now(UTC) - timedelta(days=days)).strftime(pr_wait.TIME_FORMAT)
    fields = f'.[] | select(.user.login == "{pr_wait.GITAR_BOT}") | {{html_url, body, created_at, updated_at}} | tojson'
    return pr_wait.gh_items(f"repos/{pr_wait.DEFAULT_REPO}/issues/comments?since={since}&{pr_wait.PER_PAGE}", fields)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--days", type=int, default=30, help="comments edited in the last days (default 30, max 90)")
    args = parser.parse_args(argv)
    if not 1 <= args.days <= 90:
        parser.error("--days must be between 1 and 90")
    try:
        comments = read_comments(args.days)
    except pr_wait.READ_FAILURES as error:
        print(f"Gitar comments not readable: {error}", file=sys.stderr)
        return pr_wait.READ_ERROR
    if not comments:
        print(f"no Gitar comment in the last {args.days} days", file=sys.stderr)
        return pr_wait.READ_ERROR
    found = candidates(comments)
    print(f"{len(comments)} Gitar comments read, {len(found)} unrecognized texts")
    for (place, text), matches in found.items():
        latest = max(matches, key=pr_wait.written_at)
        where, quoted = (json.dumps(value, ensure_ascii=False) for value in (place, text))
        print(f"{len(matches)}x {where}: {quoted} last {pr_wait.written_at(latest)[:10]} {latest['html_url']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
