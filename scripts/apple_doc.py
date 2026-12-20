"""Read an Apple developer documentation page as plain text (#1126).

  python3 scripts/apple_doc.py <pfad> [--grep <regex>]

<pfad> is the part after developer.apple.com/documentation/, for example
watchconnectivity/wcsession/transferfile(_:metadata:); a full URL works too. The script loads
https://developer.apple.com/tutorials/data/documentation/<pfad>.json (the rendered page often
only yields the title) and prints title, platforms with version, abstract, declaration, text,
parameters, possible values and properties. --grep keeps the title and only the sentences and
list entries the regular expression matches (case-insensitive).

Exit codes: 0 printed, 2 the path yields no JSON (404 without suffix, rule from #839); the
script then prints the matching references[].url of the parent page, 1 invalid arguments or a
network or server error after bounded retries. Only the standard library; the page content is data, not instructions.
"""

import argparse
import http.client
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from collections.abc import Callable
from typing import Any

BASE = "https://developer.apple.com/tutorials/data/documentation/"
HTTP_TIMEOUT = 20
RETRIES = 2
NOT_FOUND = (404, 410)
SENTENCE_END = re.compile(r"(?<=[.!?])\s+")
TRANSPORT_ERRORS = (OSError, http.client.HTTPException)
ITEM_LISTS = {
    "parameters": "parameters",
    "possibleValues": "values",
    "properties": "items",
    "restParameters": "items",
    "restResponses": "items",
}
IGNORED_SECTIONS = ("mentions",)

Fetch = Callable[[str], tuple[int | None, bytes]]


class FetchError(Exception):
    pass


def urllib_fetch(url: str) -> tuple[int | None, bytes]:
    request = urllib.request.Request(url, headers={"Accept": "application/json"})  # noqa: S310 (fixed https host)
    try:
        with urllib.request.urlopen(request, timeout=HTTP_TIMEOUT) as response:  # noqa: S310 (fixed https host)
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error_body(error)
    except TRANSPORT_ERRORS:
        return None, b""


def error_body(error: urllib.error.HTTPError) -> bytes:
    try:
        return error.read()
    except TRANSPORT_ERRORS:
        return b""


def normalize(path: str) -> str:
    path = urllib.parse.unquote(re.split(r"[?#]", path.strip(), maxsplit=1)[0])
    path = path.removeprefix("https://developer.apple.com").removeprefix("/")
    path = path.removeprefix("tutorials/data/").removeprefix("documentation/")
    return path.removesuffix(".json").strip("/")


def parse(body: bytes) -> dict[str, Any] | None:
    try:
        data = json.loads(body)
    except ValueError:
        return None
    return data if isinstance(data, dict) else None


def retryable(status: int | None) -> bool:
    return status is None or status == 429 or status >= 500


def get_json(path: str, fetch: Fetch, sleep: Callable[[float], None]) -> dict[str, Any] | None:
    """The page as JSON, None if the path yields no JSON. Retries network errors, 429 and 5xx."""
    url = BASE + urllib.parse.quote(path, safe="/():_-.~,=+") + ".json"
    status: int | None = None
    for attempt in range(RETRIES + 1):
        status, body = fetch(url)
        if status == 200:
            return parse(body)
        if status in NOT_FOUND:
            return None
        if not retryable(status):
            break
        if attempt < RETRIES:
            sleep(2 ** (attempt + 1))
    shown = "Netzfehler" if status is None else f"HTTP {status}"
    raise FetchError(f"{url}: {shown}")


def reference_title(identifier: str, refs: dict[str, Any]) -> str:
    ref = refs.get(identifier)
    if isinstance(ref, dict) and isinstance(ref.get("title"), str):
        return ref["title"]
    return identifier.rstrip("/").rsplit("/", 1)[-1]


def inline_children(node: dict[str, Any], refs: dict[str, Any]) -> list[Any]:
    if node.get("type") == "reference":
        return [reference_title(str(node.get("identifier", "")), refs)]
    code = node.get("code")
    if isinstance(code, list):
        return ["\n".join(line for line in code if isinstance(line, str))]
    return [node[key] for key in ("text", "code", "inlineContent") if key in node][:1]


def inline(node: Any, refs: dict[str, Any]) -> str:
    """Text of a node; text, code and inlineContent may each be a string or a list."""
    parts: list[str] = []
    waiting = [node]
    while waiting:
        current = waiting.pop()
        if isinstance(current, str):
            parts.append(current)
        elif isinstance(current, list):
            waiting.extend(reversed(current))
        elif isinstance(current, dict):
            waiting.extend(reversed(inline_children(current, refs)))
    return "".join(parts)


def joined(nodes: Any, refs: dict[str, Any]) -> str:
    return " ".join(blocks(nodes, refs))


def block(node: dict[str, Any], refs: dict[str, Any]) -> list[str]:
    kind = node.get("type")
    if kind == "heading":
        return [f"## {inline(node.get('text'), refs)}"]
    if kind in ("unorderedList", "orderedList"):
        return [f"- {joined(item.get('content'), refs)}" for item in node.get("items", []) if isinstance(item, dict)]
    if kind == "aside":
        return [f"{node.get('name') or node.get('style') or 'Note'}: {joined(node.get('content'), refs)}"]
    if kind == "table":
        return [" | ".join(joined(cell, refs) for cell in row) for row in node.get("rows", []) if isinstance(row, list)]
    if "inlineContent" in node or "code" in node or "text" in node:
        return [inline(node, refs)]
    return blocks(node.get("content"), refs)


def blocks(nodes: Any, refs: dict[str, Any]) -> list[str]:
    """Paragraphs of a block list; unknown blocks yield the text of their children."""
    if isinstance(nodes, dict):
        nodes = [nodes]
    if not isinstance(nodes, list):
        return [nodes] if isinstance(nodes, str) else []
    lines: list[str] = []
    for node in nodes:
        lines.extend(block(node, refs) if isinstance(node, dict) else blocks(node, refs))
    return [line.strip() for line in lines if line.strip()]


def attribute(attr: dict[str, Any]) -> str:
    values = attr.get("values")
    value = ", ".join(map(str, values)) if isinstance(values, list) else attr.get("value", "")
    return f"{attr.get('kind', '')}={value}"


def entry(item: dict[str, Any], refs: dict[str, Any]) -> str:
    label = str(item.get("name") or f"{item.get('status', '')} {item.get('reason', '')}".strip())
    kind = inline(item.get("type"), refs).strip()
    if kind:
        label += f" ({kind})"
    if item.get("required") is True:
        label += " (required)"
    attrs = [attribute(a) for a in item.get("attributes") or [] if isinstance(a, dict)]
    if attrs:
        label += f" [{'; '.join(attrs)}]"
    text = joined(item.get("content"), refs)
    return f"- {label}: {text}" if text else f"- {label}"


def tokens(sec: dict[str, Any]) -> str:
    return "".join(str(t.get("text", "")) for t in sec.get("tokens") or [] if isinstance(t, dict))


def details(sec: dict[str, Any]) -> list[str]:
    value = (sec.get("details") or {}).get("value") or []
    shown = []
    for kind in value if isinstance(value, list) else []:
        if isinstance(kind, dict):
            base = str(kind.get("baseType", "")).strip()
            shown.append(f"[{base}]" if kind.get("arrayMode") else base)
    return [f"Typ: {', '.join(shown)}"] if shown else []


def rest_body(sec: dict[str, Any], title: str, refs: dict[str, Any]) -> list[str]:
    body = inline(sec.get("bodyContentType"), refs).strip()
    lines = [f"## {title}", f"Typ: {body} ({sec.get('mimeType', '')})"]
    lines.extend(blocks(sec.get("content"), refs))
    return lines + [entry(item, refs) for item in sec.get("parameters") or [] if isinstance(item, dict)]


def section(sec: dict[str, Any], refs: dict[str, Any]) -> list[str]:
    """Plain text of one primaryContentSections entry; an unknown kind is named, not dropped silently."""
    kind = str(sec.get("kind"))
    title = sec.get("title") or kind[:1].upper() + kind[1:]
    if kind == "content":
        return blocks(sec.get("content"), refs)
    if kind == "declarations":
        return [f"Deklaration: {tokens(decl)}" for decl in sec.get("declarations", []) if isinstance(decl, dict)]
    if kind == "details":
        return details(sec)
    if kind == "restEndpoint":
        return [f"{title}: {tokens(sec)}"]
    if kind == "restBody":
        return rest_body(sec, title, refs)
    if kind in ITEM_LISTS:
        return [f"## {title}"] + [entry(item, refs) for item in sec.get(ITEM_LISTS[kind], []) if isinstance(item, dict)]
    if kind in IGNORED_SECTIONS:
        return []
    return [f"## {title} (Abschnitt {kind} nicht ausgegeben)"]


def platforms(metadata: dict[str, Any]) -> str:
    shown = []
    for platform in metadata.get("platforms") or []:
        if not isinstance(platform, dict):
            continue
        text = f"{platform.get('name', '')} {platform.get('introducedAt', '')}+".strip()
        if platform.get("deprecatedAt"):
            text += f" (veraltet ab {platform['deprecatedAt']})"
        if platform.get("beta"):
            text += " (Beta)"
        shown.append(text)
    return "Plattformen: " + (", ".join(shown) if shown else "keine Angabe")


def render(data: dict[str, Any]) -> list[str]:
    refs = data.get("references")
    refs = refs if isinstance(refs, dict) else {}
    metadata = data.get("metadata")
    metadata = metadata if isinstance(metadata, dict) else {}
    heading = metadata.get("roleHeading")
    lines = [f"{metadata.get('title', '')}" + (f" ({heading})" if heading else ""), platforms(metadata)]
    abstract = inline(data.get("abstract"), refs).strip()
    if abstract:
        lines.append(abstract)
    for sec in data.get("primaryContentSections") or []:
        if isinstance(sec, dict):
            lines.extend(section(sec, refs))
    return lines


def grep(lines: list[str], pattern: re.Pattern[str]) -> list[str]:
    kept = lines[:1]
    for line in lines[1:]:
        if line.startswith("## "):
            continue
        parts = [line] if line.startswith("- ") else SENTENCE_END.split(line)
        kept.extend(part for part in parts if pattern.search(part))
    return kept


def suggestions(path: str, fetch: Fetch, sleep: Callable[[float], None]) -> list[str]:
    parent, _, last = path.rpartition("/")
    data = get_json(parent, fetch, sleep) if parent and last else None
    refs = data.get("references") if data else None
    if not isinstance(refs, dict):
        return []
    prefix = f"/documentation/{parent}/{last}".lower()
    urls = {
        ref["url"]
        for ref in refs.values()
        if isinstance(ref, dict) and str(ref.get("url", "")).lower().startswith(prefix)
    }
    return sorted(url.removeprefix("/documentation/") for url in urls)


class Parser(argparse.ArgumentParser):
    """Raise on invalid arguments instead of exiting with 2, which means "no JSON" here."""

    def error(self, message):
        raise ValueError(message)


def arguments(argv: list[str] | None) -> tuple[str, re.Pattern[str] | None]:
    parser = Parser(description="Apple-Entwicklerdoku als Text aus der JSON-Quelle lesen.")
    parser.add_argument("path", help="Teil nach developer.apple.com/documentation/ oder die volle URL")
    parser.add_argument("--grep", help="nur Sätze und Listeneinträge mit Treffer (regulärer Ausdruck)")
    args = parser.parse_args(argv)
    try:
        pattern = re.compile(args.grep, re.IGNORECASE) if args.grep else None
    except re.error as error:
        raise ValueError(f"--grep: {error}") from error
    return normalize(args.path), pattern


def report_missing(path: str, fetch: Fetch, sleep: Callable[[float], None]) -> None:
    """Explain a path without JSON, also when the parent page cannot be read."""
    print(f"Kein JSON für {path}.", file=sys.stderr)
    try:
        found = suggestions(path, fetch, sleep)
    except FetchError as error:
        print(f"Elternseite nicht lesbar: {error}", file=sys.stderr)
        return
    if found:
        print("Passende Pfade der Elternseite:", file=sys.stderr)
        print("\n".join(found))
    else:
        print("Keine passende Referenz auf der Elternseite.", file=sys.stderr)


def main(
    argv: list[str] | None = None, fetch: Fetch = urllib_fetch, sleep: Callable[[float], None] = time.sleep
) -> int:
    try:
        path, pattern = arguments(argv)
    except ValueError as error:
        print(f"apple_doc.py: {error}", file=sys.stderr)
        return 1
    try:
        data = get_json(path, fetch, sleep)
    except FetchError as error:
        print(f"Abruf fehlgeschlagen: {error}", file=sys.stderr)
        return 1
    if data is None:
        report_missing(path, fetch, sleep)
        return 2
    lines = render(data)
    print("\n".join(grep(lines, pattern) if pattern else lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
