"""Prüft, dass die OpenSpec-Werkzeugkette tar ab 8.0.2 auflöst (Issue #629).

OpenSpec bringt `skills` mit, das `tar@^7` verlangt; die bekannten Lücken sind
erst in tar 8 behoben. tools/openspec/package.json legt tar per `overrides`
fest, dieser Test prüft das Ergebnis im Lock.
"""

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LOCK = ROOT / "tools" / "openspec" / "package-lock.json"
MINIMUM = (8, 0, 2)
TAR = "node_modules/tar"


def _version(text: str) -> tuple[int, ...] | None:
    try:
        return tuple(int(part) for part in text.split("-", 1)[0].split("."))
    except ValueError:
        return None


def check(lock: dict) -> list[str]:
    """Liefert die Verstöße; leer bedeutet gültig. Ohne tar im Lock gibt es kein Risiko."""
    problems = []
    for path, entry in lock.get("packages", {}).items():
        if path != TAR and not path.endswith("/" + TAR):
            continue
        version = entry.get("version", "")
        parsed = _version(version)
        if parsed is None:
            problems.append(f"{path}: keine gültige Version ({version!r})")
        elif parsed < MINIMUM:
            problems.append(f"{path}: tar {version} ist älter als {'.'.join(map(str, MINIMUM))}")
    return problems


def _lock(version: str | None, path: str = TAR) -> dict:
    packages = {"": {"name": "gainer-openspec-tooling"}}
    if version is not None:
        packages[path] = {"version": version}
    return {"lockfileVersion": 3, "packages": packages}


class OpenSpecToolingLockTest(unittest.TestCase):
    def test_tar_8_passes(self) -> None:
        self.assertEqual(check(_lock("8.1.2")), [])

    def test_minimum_passes(self) -> None:
        self.assertEqual(check(_lock("8.0.2")), [])

    def test_tar_7_fails(self) -> None:
        self.assertEqual(check(_lock("7.5.24")), [f"{TAR}: tar 7.5.24 ist älter als 8.0.2"])

    def test_nested_tar_7_fails(self) -> None:
        nested = "node_modules/skills/" + TAR
        self.assertEqual(
            check(_lock("7.5.24", nested)), [f"{nested}: tar 7.5.24 ist älter als 8.0.2"]
        )

    def test_invalid_version_fails(self) -> None:
        self.assertEqual(check(_lock("")), [f"{TAR}: keine gültige Version ('')"])

    def test_missing_tar_passes(self) -> None:
        self.assertEqual(check(_lock(None)), [])

    def test_repository_lock(self) -> None:
        lock = json.loads(LOCK.read_text(encoding="utf-8"))
        self.assertEqual(check(lock), [])


if __name__ == "__main__":
    unittest.main()
