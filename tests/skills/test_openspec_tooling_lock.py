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


def _version(text: str) -> tuple[int, ...]:
    core = text.split("-", 1)[0]
    return tuple(int(part) for part in core.split("."))


def check(lock: dict) -> list[str]:
    """Liefert die Verstöße; leer bedeutet gültig. Ohne tar im Lock gibt es kein Risiko."""
    entry = lock.get("packages", {}).get(TAR)
    if entry is None:
        return []
    version = entry.get("version", "")
    if _version(version) < MINIMUM:
        return [f"tar {version} ist älter als {'.'.join(map(str, MINIMUM))}"]
    return []


def _lock(version: str | None) -> dict:
    packages = {"": {"name": "gainer-openspec-tooling"}}
    if version is not None:
        packages[TAR] = {"version": version}
    return {"lockfileVersion": 3, "packages": packages}


class OpenSpecToolingLockTest(unittest.TestCase):
    def test_tar_8_passes(self) -> None:
        self.assertEqual(check(_lock("8.1.2")), [])

    def test_minimum_passes(self) -> None:
        self.assertEqual(check(_lock("8.0.2")), [])

    def test_tar_7_fails(self) -> None:
        self.assertEqual(check(_lock("7.5.24")), ["tar 7.5.24 ist älter als 8.0.2"])

    def test_missing_tar_passes(self) -> None:
        self.assertEqual(check(_lock(None)), [])

    def test_repository_lock(self) -> None:
        lock = json.loads(LOCK.read_text(encoding="utf-8"))
        self.assertEqual(check(lock), [])


if __name__ == "__main__":
    unittest.main()
