#!/usr/bin/env python3
"""Übernimmt geprüfte Übungszeichnungen nach assets/exercises/.

Nutzung (aus apps/mobile):
    git clone https://github.com/bryllim/workout-guide <quelle>
    git -C <quelle> checkout aac599224bb9780305239607ef98540b7e0ce389
    python3 -I tool/extract_exercise_drawings.py <quelle>

Quelle und Lizenz (CC BY-SA 4.0) stehen in assets/exercises/LICENSE.txt, die
Auswahl in lib/domain/models/training/exercise_drawings.dart. Die Quelle wird
nicht eingecheckt. Sie gilt als Daten: Alles außer genau einem Pfad mit den
bekannten Attributen bricht ab, und jede Datei wird neu geschrieben. Es braucht
nur die Python-Standardbibliothek.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

APP = Path(__file__).resolve().parent.parent
TABLE = APP / "lib/domain/models/training/exercise_drawings.dart"
TARGET = APP / "assets/exercises"
SOURCE = "packages/workout-guide/assets"

# Zeile der Auswahl: `benchPress('bench-press', '0042', …`.
DRAWING = re.compile(r"^  \w+\(\s*'([a-z-]+)',\s*'\d{4}',", re.MULTILINE)

# Wortgleich mit jeder Datei der Quelle; der Pfad enthält nur Befehle und Zahlen.
FRAME = re.compile(
    r'<svg xmlns="http://www\.w3\.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">'
    r'<path fill="#fff" fill-rule="evenodd" d="([MmLlHhVvCcSsQqTtAaZz\d\s,.-]+)"/></svg>\s*'
)

# Die Quelle zeichnet Phase 3 um diesen Faktor größer als Phase 1, beide um die
# Bildmitte. Die größere viewBox gleicht das aus, sonst „pumpt“ die Figur.
SCALE = 1.104
SIDE = round(512 * SCALE, 1)
OFFSET = round((512 - SIDE) / 2, 1)

# Phase der Quelle -> Nummer und viewBox im Asset. Phase 2 entfällt.
FRAMES = {"frame-1": ("1", "0 0 512 512"), "frame-3": ("2", f"{OFFSET} {OFFSET} {SIDE} {SIDE}")}


def convert(svg: str, view_box: str) -> str:
    """Schreibt die Zeichnung neu; der Pfad bleibt unverändert."""
    match = FRAME.fullmatch(svg)
    if match is None:
        raise ValueError("enthält etwas anderes als genau einen bekannten Pfad")
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view_box}">'
        f'<path fill-rule="evenodd" d="{match.group(1)}"/></svg>\n'
    )


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit("Nutzung: python3 -I tool/extract_exercise_drawings.py <workout-guide>")
    source = Path(sys.argv[1]).resolve() / SOURCE
    names = DRAWING.findall(TABLE.read_text(encoding="utf-8"))
    if not names:
        sys.exit(f"Keine Zeichnungen in {TABLE.name} gefunden.")
    drawings: dict[str, str] = {}
    for name in names:
        for frame, (number, view_box) in FRAMES.items():
            path = source / name / f"{frame}.svg"
            try:
                drawings[f"{name}-{number}.svg"] = convert(path.read_text(encoding="utf-8"), view_box)
            except ValueError as error:
                sys.exit(f"{path}: {error}")
    TARGET.mkdir(exist_ok=True)
    for old in TARGET.glob("*.svg"):
        old.unlink()
    for file_name, svg in drawings.items():
        (TARGET / file_name).write_text(svg, encoding="utf-8")
    print(f"{len(names)} Zeichnungen, {sum(map(len, drawings.values()))} Bytes")


if __name__ == "__main__":
    main()
