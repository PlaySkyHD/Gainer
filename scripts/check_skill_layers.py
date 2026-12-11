#!/usr/bin/env python3
"""Validate direct calls from skill headers; generate the registry or call graph."""

import argparse
import json
import re
import sys
from pathlib import Path


def read_metadata(name, text):
    match = re.match(r"^---\n(.*?)\n---\n", text, re.DOTALL)
    if not match:
        raise ValueError(f"{name}: missing YAML frontmatter")
    blocks = re.findall(r"^metadata:\s*\n((?:[ \t]+[^\n]*\n|\n)*)", match[1] + "\n", re.MULTILINE)
    if len(blocks) != 1:
        raise ValueError(f"{name}: expected exactly one metadata mapping")
    block = blocks[0]
    layers = re.findall(r'^ {2}layer: ["\x27]?([1-5])["\x27]?\s*$', block, re.MULTILINE)
    if len(layers) != 1:
        raise ValueError(f"{name}: metadata.layer must be an integer from 1 to 5")
    spec: dict[str, object] = {"layer": int(layers[0])}
    for field, key in [("direct_skills", "calls"), ("direct_scripts", "scripts")]:
        values = re.findall(r"^ {2}" + field + r":([^\n]*(?:\n(?! {2}\w+:)[^\n]*)*)", block, re.MULTILINE)
        if len(values) != 1:
            raise ValueError(f"{name}: expected exactly one metadata.{field}")
        try:
            items = json.loads(values[0].strip())
        except ValueError as error:
            raise ValueError(f"{name}: metadata.{field} must be a JSON-compatible YAML flow list") from error
        if not isinstance(items, list) or any(not isinstance(item, str) or not item for item in items):
            raise ValueError(f"{name}: metadata.{field} must be a list of nonempty strings")
        if len(items) != len(set(items)):
            raise ValueError(f"{name}: duplicate calls in metadata.{field}")
        spec[key] = sorted(items)
    return spec


def validate_scripts(name, scripts, root):
    errors = []
    for script in scripts:
        path = Path(script)
        if (
            not re.fullmatch(r"[A-Za-z0-9_./-]+", script)
            or path.is_absolute()
            or path.as_posix() != script
            or any(p in ("..", ".") for p in script.split("/"))
            or not (root / path).resolve().is_relative_to(root)
            or not (root / path).is_file()
        ):
            errors.append(f"{name}: invalid/missing repository script {script}")
    return errors


def validate_alias_sources(aliases, discovered):
    errors: list[str] = []
    if not aliases.is_dir():
        return errors
    for alias in aliases.iterdir():
        if alias.is_symlink() and alias.name not in discovered:
            errors.append(f"{alias.name}: unregistered Claude skill alias")
        elif alias.is_dir() and (alias / "SKILL.md").is_file() and not alias.is_symlink():
            errors.append(f"{alias.name}: Claude-only skill/copy; source must live in .agents")
    return errors


def validate_dependencies(name, layer, calls, registry):
    errors = []
    for child in calls:
        target_layer = registry.get(child, {}).get("layer")
        if type(target_layer) is not int:
            errors.append(f"{name}: unknown/invalid dependency {child}")
        elif target_layer >= layer:
            errors.append(f"{name} L{layer} -> {child} L{target_layer}: must call a lower layer")
    return errors


def validate_frontmatter(name, layer, text):
    match = re.match(r"^---\n(.*?)\n---\n", text, re.DOTALL)
    if not match:
        return [f"{name}: missing YAML frontmatter"]
    frontmatter = match[1]
    errors = []
    if not re.search(r"^name: " + re.escape(name) + r"\s*$", frontmatter, re.MULTILINE):
        errors.append(f"{name}: folder and frontmatter name disagree")
    if not re.search(r'^ {2}layer: ["\x27]?' + str(layer) + r'["\x27]?\s*$', frontmatter, re.MULTILINE):
        errors.append(f"{name}: metadata.layer disagrees with registry")
    return errors


def validate_links(name, path, text, calls):
    errors = []
    for raw_link in re.findall(r"\[[^\]]*\]\(([^)]+)\)", text):
        link = raw_link.split("#", 1)[0]
        if "://" in link or not link.endswith("SKILL.md"):
            continue
        target = (path.parent / link).resolve()
        if target == path.resolve():
            continue
        if not target.is_file():
            errors.append(f"{name}: broken skill link {link}")
        elif target.parent.name not in calls:
            errors.append(f"{name}: undeclared skill link {link}")
    return errors


def validate_skill(name, spec, registry, path, aliases):
    layer = spec.get("layer")
    if type(layer) is not int or not 1 <= layer <= 5:
        return [f"{name}: layer must be an integer from 1 to 5"]
    calls = spec.get("calls")
    if not isinstance(calls, list) or any(not isinstance(c, str) for c in calls):
        return [f"{name}: calls must be a list of skill names"]
    errors = validate_dependencies(name, layer, calls, registry)
    if len(calls) != len(set(calls)):
        errors.append(f"{name}: duplicate calls")
    if path is None:
        return errors
    text = path.read_text()
    errors.extend(validate_frontmatter(name, layer, text))
    errors.extend(validate_links(name, path, text, calls))
    alias = aliases / name
    if not alias.is_symlink() or alias.resolve() != path.parent.resolve():
        errors.append(f"{name}: Claude alias must symlink to .agents source")
    return errors


def load_registry(root):
    """Return the canonical registry and source errors without changing any files."""
    root = Path(root).resolve()
    home = root / ".agents/skills"
    discovered = {p.parent.name: p for p in home.glob("*/SKILL.md")}
    registry = {}
    errors = []
    for name, path in sorted(discovered.items()):
        if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", name):
            errors.append(f"{name}: invalid skill name")
            continue
        try:
            registry[name] = read_metadata(name, path.read_text())
        except ValueError as error:
            errors.append(str(error))
    aliases = root / ".claude/skills"
    errors.extend(validate_alias_sources(aliases, discovered))
    for name, spec in registry.items():
        errors.extend(validate_skill(name, spec, registry, discovered[name], aliases))
        errors.extend(validate_scripts(name, spec["scripts"], root))
    return {"version": 2, "skills": registry}, errors


def validate(root, check_registry=True, check_html=False):
    expected, errors = load_registry(root)
    if check_registry:
        actual = json.loads((Path(root) / ".agents/skills/layers.json").read_text())
        if not isinstance(actual, dict) or not isinstance(actual.get("skills"), dict):
            raise ValueError("layers.json must contain a skills mapping; regenerate with --write-registry")
        for name in sorted(set(actual.get("skills", {})) - set(expected["skills"])):
            errors.append(f"{name}: registered skill has no SKILL.md")
        if actual != expected:
            errors.append(
                "layers.json differs from skill metadata; run python3 scripts/check_skill_layers.py --write-registry"
            )
    if check_html:
        snapshot = Path(root) / "docs/skill-graph.html"
        if not snapshot.is_file() or snapshot.read_text(encoding="utf-8") != render_html(call_graph(expected)):
            errors.append(
                "docs/skill-graph.html differs from skill metadata/template; run python3 scripts/check_skill_layers.py --write-registry"
            )
    return errors


def call_graph(registry):
    skills = registry["skills"]
    scripts = sorted({script for spec in skills.values() for script in spec["scripts"]})
    nodes = [
        {"id": "skill:" + name, "kind": "skill", "name": name, "layer": spec["layer"]}
        for name, spec in sorted(skills.items())
    ]
    nodes.extend({"id": "script:" + path, "kind": "script", "path": path} for path in scripts)
    edges: list[dict] = []
    for name, spec in sorted(skills.items()):
        for kind, field in [("skill", "calls"), ("script", "scripts")]:
            edges.extend(
                {"source": "skill:" + name, "target": kind + ":" + target, "kind": kind}
                for target in sorted(spec[field])
            )
    return {"version": 1, "nodes": nodes, "edges": edges}


def mermaid(graph):
    ids = {node["id"]: f"n{index}" for index, node in enumerate(graph["nodes"])}
    lines = ["flowchart TD"]
    for layer in range(1, 6):
        lines.append(f'  subgraph L{layer}["L{layer}"]')
        for node in graph["nodes"]:
            if node.get("layer") == layer:
                lines.append(f'    {ids[node["id"]]}["{node["name"]}"]')
        lines.append("  end")
    lines.append('  subgraph scripts["Skripte"]')
    for node in graph["nodes"]:
        if node["kind"] == "script":
            lines.append(f'    {ids[node["id"]]}["{node["path"]}"]')
    lines.append("  end")
    for edge in graph["edges"]:
        lines.append(f"  {ids[edge['source']]} -->|{edge['kind']}| {ids[edge['target']]}")
    return "\n".join(lines) + "\n"


def render_html(graph):
    """Embed sorted graph data as inert JSON in the offline, dependency-free view."""
    template = Path(__file__).with_name("skill_graph.html").read_text(encoding="utf-8")
    if template.count("__SKILL_GRAPH_DATA__") != 1:
        raise ValueError("skill_graph.html must contain exactly one graph data placeholder")
    data = json.dumps(graph, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    for character, escaped in [
        ("<", "\\u003c"),
        (">", "\\u003e"),
        ("&", "\\u0026"),
        ("\u2028", "\\u2028"),
        ("\u2029", "\\u2029"),
    ]:
        data = data.replace(character, escaped)
    return template.replace("__SKILL_GRAPH_DATA__", data)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group()
    action.add_argument(
        "--write-registry",
        action="store_true",
        help="Regenerate layers.json and docs/skill-graph.html from valid skill headers",
    )
    action.add_argument("--format", choices=["json", "mermaid", "html"], help="Export validated direct calls to stdout")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    try:
        errors = validate(root, check_registry=not args.write_registry, check_html=not args.write_registry)
        if not errors:
            registry, _ = load_registry(root)
            if args.write_registry:
                html = render_html(call_graph(registry))
                (root / ".agents/skills/layers.json").write_text(
                    json.dumps(registry, indent=2, ensure_ascii=False) + "\n"
                )
                snapshot = root / "docs/skill-graph.html"
                snapshot.parent.mkdir(exist_ok=True)
                snapshot.write_text(html, encoding="utf-8")
            elif args.format:
                graph = call_graph(registry)
                if args.format == "html":
                    print(render_html(graph), end="")
                    return 0
                print(
                    json.dumps(graph, indent=2, ensure_ascii=False) if args.format == "json" else mermaid(graph),
                    end="\n" if args.format == "json" else "",
                )
                return 0
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"Skill validation failed: {error}", file=sys.stderr)
        return 1
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print("Skill layers, dependencies and aliases are valid.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
