#!/usr/bin/env python3
"""Check the registered skill dependency graph, local calls and Claude aliases."""
import argparse
import json
from pathlib import Path
import re
import sys


def validate(root):
    root = Path(root).resolve()
    home = root / ".agents/skills"
    registry = json.loads((home / "layers.json").read_text())["skills"]
    discovered = {p.parent.name: p for p in home.glob("*/SKILL.md")}
    errors = []
    aliases = root / ".claude/skills"
    if aliases.is_dir():
        for alias in aliases.iterdir():
            if alias.is_symlink() and alias.name not in discovered:
                errors.append(f"{alias.name}: unregistered Claude skill alias")
            elif alias.is_dir() and (alias / "SKILL.md").is_file() and not alias.is_symlink():
                errors.append(f"{alias.name}: Claude-only skill/copy; source must live in .agents")
    for missing in sorted(set(discovered) - set(registry)):
        errors.append(f"{missing}: missing registry entry")
    for missing in sorted(set(registry) - set(discovered)):
        errors.append(f"{missing}: registered skill has no SKILL.md")
    for name, spec in registry.items():
        layer = spec.get("layer")
        if type(layer) is not int or not 1 <= layer <= 5:
            errors.append(f"{name}: layer must be an integer from 1 to 5")
            continue
        calls = spec.get("calls")
        if not isinstance(calls, list) or any(not isinstance(c, str) for c in calls):
            errors.append(f"{name}: calls must be a list of skill names")
            continue
        if len(calls) != len(set(calls)):
            errors.append(f"{name}: duplicate calls")
        for child in calls:
            target = registry.get(child, {})
            target_layer = target.get("layer")
            if type(target_layer) is not int:
                errors.append(f"{name}: unknown/invalid dependency {child}")
            elif target_layer >= layer:
                errors.append(f"{name} L{layer} -> {child} L{target_layer}: must call a lower layer")
        path = discovered.get(name)
        if path is None:
            continue
        text = path.read_text()
        match = re.match(r"^---\n(.*?)\n---\n", text, re.S)
        if not match:
            errors.append(f"{name}: missing YAML frontmatter")
            continue
        frontmatter = match[1]
        if not re.search(r"^name: " + re.escape(name) + r"\s*$", frontmatter, re.M):
            errors.append(f"{name}: folder and frontmatter name disagree")
        if not re.search(r'^  layer: ["\x27]?' + str(layer) + r'["\x27]?\s*$', frontmatter, re.M):
            errors.append(f"{name}: metadata.layer disagrees with registry")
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
        alias = root / ".claude/skills" / name
        if not alias.is_symlink() or alias.resolve() != path.parent.resolve():
            errors.append(f"{name}: Claude alias must symlink to .agents source")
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
