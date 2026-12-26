# Proposal

## Why

Das Sonar-Gate `playskyhd_gainer_app` von PR #1209 war wegen zweier leerer Swift-Funktionen (`swift:S1186`) rot. Lokal meldete das kein Werkzeug; der Fix kostete einen neuen Head, einen vollen CI-Lauf und eine weitere Review-Runde (Issue #1210).

## What Changes

- `scripts/check_ios_sources.py` meldet zusätzlich jede `func` mit leerem Rumpf in den Swift-Dateien der iOS-App außer `*.g.swift`, mit Datei, Zeile und Abhilfe, und endet dann mit Exit 1.
- `.agents/instructions/ios.instructions.md`, Abschnitt „Swift“, nennt Regel und Prüfbefehl.
- `.github/workflows/mobile.yml`, Job `flutter-checks`: Der Schrittname nennt beide Prüfungen; der Befehl bleibt gleich.

Non-Goals: Swift-Code (kein Verstoß im Bestand), andere Swift-Regeln von Sonar, ein Swift-Linter, `scripts/ci_changes.py`. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Lokale Prüfung von Sonar swift:S1186“; bestehende Anforderungen bleiben unverändert.

## Impact

`scripts/check_ios_sources.py`, `tests/skills/test_check_ios_sources.py`, `.agents/instructions/ios.instructions.md`, `.github/workflows/mobile.yml`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
