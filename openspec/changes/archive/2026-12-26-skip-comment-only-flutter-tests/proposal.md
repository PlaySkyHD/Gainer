# Proposal

## Why

`scripts/affected_flutter_tests.py` zählt eine Dart-Datei auch dann als geändert, wenn sich nur Kommentare geändert haben. In PR #1293 wählte es deshalb 386 statt 7 Testdateien, der lokale Lauf dauerte rund 55 Minuten (#1294).

## What Changes

- Dateien, die sich gegenüber der Merge-Basis nur in Kommentar- oder Leerzeilen unterscheiden, zählen nicht als geändert und stehen auf stderr.
- Im Zweifel zählt eine Datei weiter als geändert.

Non-Goals: Kommentare hinter Code, Blockkommentare, die Auswahl der S3776-Prüfung, die CI (sie testet weiter alles). Keine Breaking Changes. Security: keine Daten, keine neuen Eingaben. Zuordnung: Agent-Workflow, kein Produktverhalten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zu reinen Kommentaränderungen.

## Impact

- `scripts/affected_flutter_tests.py` und `tests/skills/test_affected_flutter_tests.py`.
