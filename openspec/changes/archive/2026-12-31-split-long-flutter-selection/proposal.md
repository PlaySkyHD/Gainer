# Proposal: Lange Auswahl von Flutter-Tests aufteilen

## Why

`scripts/affected_flutter_tests.py` erkennt lange Läufe nur an `test/ui/training` als Ordner oder einem Ordner darüber. Eine Auswahl aus vielen anderen Pfaden bekommt keinen Hinweis und keine Aufteilung (#1364). In #1334 (290 Dateien) wurden zwei von Hand geteilte Läufe am Zeitlimit gestoppt und ganz wiederholt, rund eine Stunde Verlust.

## What Changes

- Mehr als 100 gewählte Testdateien gelten als langer Lauf; der Hinweis nennt `--shards <n>` mit passender Zahl.
- `--shards <n>` gibt je Teil einen Testbefehl mit eigener Dateiliste und eigenem JSON-Bericht aus. Nach einem Abbruch werden nur die unfertigen Teile wiederholt.
- Die Mobile-Instructions beschreiben Aufteilung und Wiederaufnahme.

**Non-Goals:** CI-Shards, Änderungen an `apps/mobile/tool/test_shard.py`, automatische Wiederholung, Auswertung je Testdatei. Keine Breaking Changes: Ohne `--shards` bleiben Pfade und Testbefehl gleich.

## Capabilities

### Modified Capabilities

- `agent-workflows`: „Betroffene Flutter-Tests per Skript“ gilt für die letzte Zeile ohne `--shards`; neue Anforderung „Lange Auswahl von Flutter-Tests aufteilen“.

## Impact

- `scripts/affected_flutter_tests.py`, `tests/skills/test_affected_flutter_tests.py`, `.agents/instructions/mobile.instructions.md`. Keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit: keine Auswirkung; Listen und Berichte liegen in einem eigenen Temp-Verzeichnis und enthalten nur Testpfade und Testergebnisse.
- Einordnung: Entwicklungswerkzeug, keine Produktfunktion.
