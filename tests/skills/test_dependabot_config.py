"""Prüft den Dependabot-Eintrag für die OpenSpec-CLI in .github/dependabot.yml.

Ohne PyYAML: der Listeneintrag wird zeilenbasiert gelesen. Erwartet wird ein
npm-Eintrag für /tools/openspec mit monatlichem Intervall, einer Gruppe nur für
Minor/Patch und ohne ignore-Regel, damit Majors als eigener PR kommen.
Gelesen werden `directory:` und `update-types` in Flow-Schreibweise
(`[minor, patch]`); andere Schreibweisen lässt der Test bewusst fehlschlagen.
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONFIG = ROOT / ".github" / "dependabot.yml"
DIRECTORY = "/tools/openspec"


def _entries(text: str) -> list[list[str]]:
    """Teilt `updates:` in Listeneinträge auf (Zeilen ohne Kommentare)."""
    entries: list[list[str]] = []
    for raw in text.splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line:
            continue
        if re.match(r"^\s*-\s+package-ecosystem:", line):
            entries.append([line])
        elif entries and line.startswith(" "):
            entries[-1].append(line)
        elif entries:
            break
    return entries


def _value(lines: list[str], key: str) -> str | None:
    for line in lines:
        match = re.match(rf"^\s*(?:-\s+)?{key}:\s*(\S.*)$", line)
        if match:
            return match.group(1).strip().strip("\"'")
    return None


def check(text: str) -> list[str]:
    """Liefert die verletzten Punkte; leer bedeutet gültig."""
    matches = [
        entry
        for entry in _entries(text)
        if _value(entry, "package-ecosystem") == "npm"
        and _value(entry, "directory") == DIRECTORY
    ]
    if not matches:
        return [f"npm-Eintrag für {DIRECTORY} fehlt"]
    entry = matches[0]
    problems = []
    if _value(entry, "interval") != "monthly":
        problems.append("interval ist nicht monthly")
    if not any(re.match(r"^\s*groups:\s*$", line) for line in entry):
        problems.append("Gruppe fehlt")
    types = [
        set(re.findall(r"\b(major|minor|patch)\b", line))
        for line in entry
        if re.match(r"^\s*update-types:", line)
    ]
    if types != [{"minor", "patch"}]:
        problems.append("Gruppe muss genau update-types [minor, patch] haben")
    if any(re.match(r"^\s*applies-to:", line) for line in entry):
        problems.append("applies-to beschränkt die Gruppe; sie soll für Version-Updates gelten")
    if any(re.match(r"^\s*ignore:", line) for line in entry):
        problems.append("ignore schließt Updates aus; Majors sollen als eigener PR kommen")
    return problems


VALID = """\
version: 2
updates:
  - package-ecosystem: nuget
    directory: /
    schedule:
      interval: weekly
  - package-ecosystem: npm
    directory: /tools/openspec
    schedule:
      interval: monthly
    groups:
      openspec:
        patterns: ["*"]
        update-types: [minor, patch]
"""


class DependabotOpenSpecTest(unittest.TestCase):
    def test_valid_entry_passes(self) -> None:
        self.assertEqual(check(VALID), [])

    def test_missing_entry_fails(self) -> None:
        text = VALID.split("  - package-ecosystem: npm")[0]
        self.assertIn(f"npm-Eintrag für {DIRECTORY} fehlt", check(text))

    def test_weekly_fails(self) -> None:
        self.assertIn(
            "interval ist nicht monthly",
            check(VALID.replace("interval: monthly", "interval: weekly")),
        )

    def test_major_in_group_fails(self) -> None:
        text = VALID.replace("[minor, patch]", "[major, minor, patch]")
        self.assertIn("Gruppe muss genau update-types [minor, patch] haben", check(text))

    def test_group_missing_fails(self) -> None:
        text = VALID.split("    groups:")[0]
        self.assertIn("Gruppe fehlt", check(text))

    def test_security_only_group_fails(self) -> None:
        text = VALID.replace(
            "        patterns:", "        applies-to: security-updates\n        patterns:"
        )
        problems = check(text)
        self.assertTrue(any(p.startswith("applies-to") for p in problems), problems)

    def test_ignore_major_fails(self) -> None:
        text = VALID + (
            "    ignore:\n"
            '      - dependency-name: "*"\n'
            '        update-types: ["version-update:semver-major"]\n'
        )
        problems = check(text)
        self.assertTrue(any(p.startswith("ignore") for p in problems), problems)

    def test_repository_config(self) -> None:
        self.assertEqual(check(CONFIG.read_text(encoding="utf-8")), [])


if __name__ == "__main__":
    unittest.main()
