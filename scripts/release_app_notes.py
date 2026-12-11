"""User-facing release notes for the app and TestFlight, derived from the draft release body.

Pure functions without network access. Only the sections "Neu und verbessert",
"Fehlerbehebungen" and "KI-Assistenten" are kept, in this order; the marker line, "Intern",
other sections and HTML comments are dropped. Used by release_guard.py (app asset) and
testflight_whats_new.py (What to Test).
"""

import json
import re

SECTIONS = ("Neu und verbessert", "Fehlerbehebungen", "KI-Assistenten")
WHATS_NEW_LIMIT = 4000
ELLIPSIS = "…"

_COMMENT = re.compile(r"<!--.*?-->", re.DOTALL)
# Only level-1/2 headings switch sections; "###" lines inside a section are ignored.
_HEADING = re.compile(r"#{1,2}\s+(\S.*)")
_BULLET = re.compile(r"[-*]\s+(\S.*)")
_LINK = re.compile(r"\[([^\]]*)\]\([^)]*\)")
_EMPHASIS = re.compile(r"\*\*|__|`")


def _plain(text):
    text = _LINK.sub(r"\1", text)
    text = _EMPHASIS.sub("", text)
    return " ".join(text.split())


def _collect(lines):
    """Map each wanted section title to its raw bullet items, in body order."""
    sections: dict[str, list[str]] = {}
    current, items = None, None
    for line in lines:
        heading = _HEADING.fullmatch(line.strip())
        if heading:
            current = heading.group(1).rstrip("#").strip()
            items = sections.setdefault(current, []) if current in SECTIONS else None
            continue
        if items is None or not line.strip():
            continue
        bullet = _BULLET.fullmatch(line.strip()) if not line[:1].isspace() else None
        if bullet:
            items.append(bullet.group(1))
        elif items and line[:1].isspace():
            items[-1] += " " + line.strip()
    return sections


def app_notes(body, version):
    """Return {"version": "X.Y.Z", "sections": [{"title", "items"}]} for the app asset."""
    text = _COMMENT.sub("", body or "")
    collected = _collect(text.splitlines())
    sections = []
    for title in SECTIONS:
        items = [item for item in (_plain(raw) for raw in collected.get(title, [])) if item]
        if items:
            sections.append({"title": title, "items": items})
    return {"version": version.removeprefix("v"), "sections": sections}


def to_json(notes):
    """Compact single-line JSON; ensure_ascii keeps it safe for $GITHUB_OUTPUT."""
    return json.dumps(notes, ensure_ascii=True, separators=(",", ":"))


def whats_new_text(notes, limit=WHATS_NEW_LIMIT):
    """Plain text for TestFlight: "Title:" lines, "• item" lines, sections split by a blank line.

    Longer text is cut after the last whole item that fits, followed by "…".
    """
    blocks = [
        [f"{section['title']}:"] + [f"• {item}" for item in section["items"]]
        for section in notes.get("sections", [])
        if section.get("items")
    ]
    full = _join(blocks)
    if len(full) <= limit:
        return full
    kept: list[list[str]] = []
    budget = limit - len(ELLIPSIS) - 1
    for block in blocks:
        partial: list[str] = []
        for line in block:
            if len(_join(kept + [partial + [line]])) > budget:
                return _finish(kept + [partial])
            partial.append(line)
        kept.append(partial)
    return _finish(kept)


def _join(blocks):
    return "\n\n".join("\n".join(block) for block in blocks if block)


def _finish(kept):
    # Drop a trailing section title without items, then mark the cut.
    if kept and len(kept[-1]) <= 1:
        kept = kept[:-1]
    text = _join(kept)
    return f"{text}\n{ELLIPSIS}" if text else ELLIPSIS
