#!/usr/bin/env python3
"""Check the registered skill dependency graph, local calls and Claude aliases."""
import argparse
import json
from pathlib import Path
import re
import sys


def validate_alias_sources(aliases, discovered):
    errors = []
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
    match = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not match:
        return [f"{name}: missing YAML frontmatter"]
    frontmatter = match[1]
    errors = []
    if not re.search(r"^name: " + re.escape(name) + r"\s*$", frontmatter, re.M):
        errors.append(f"{name}: folder and frontmatter name disagree")
    if not re.search(r'^  layer: ["\x27]?' + str(layer) + r'["\x27]?\s*$', frontmatter, re.M):
        errors.append(f"{name}: metadata.layer disagrees with registry")
    return errors


def validate_links(name, path, text, calls):
    errors = []
    for link in re.findall(r"\[[^\]]*\]\(([^)]+)\)", text):
        link = link.split("#", 1)[0]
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


def validate(root):
    root = Path(root).resolve()
    home = root / ".agents/skills"
    registry = json.loads((home / "layers.json").read_text())["skills"]
    discovered = {p.parent.name: p for p in home.glob("*/SKILL.md")}
    aliases = root / ".claude/skills"
    errors = validate_alias_sources(aliases, discovered)
    errors.extend(f"{name}: missing registry entry" for name in sorted(set(discovered) - set(registry)))
    errors.extend(f"{name}: registered skill has no SKILL.md" for name in sorted(set(registry) - set(discovered)))
    for name, spec in registry.items():
        errors.extend(validate_skill(name, spec, registry, discovered.get(name), aliases))
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    try:
        errors = validate(args.root)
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
