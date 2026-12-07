# Proposal

## Why

In PR #718 (Issue #709) blieben `flutter analyze` und der lokale S3776-Check grün; erst Sonar meldete `dart:S7112` (fehlendes `const`) in `caffeine_sheet.dart`. Der Fix kostete eine weitere CI-, Sonar- und Review-Runde. `apps/mobile/analysis_options.yaml` aktiviert `prefer_const_constructors` nicht, und `flutter_lints` 6.0.0 nimmt die Regel nicht auf. Der vorhandene Analyzer-Schritt `flutter analyze --fatal-infos` in `scripts/Verify-Mobile.ps1` erkennt den Fall deshalb nicht.

## What Changes

- `apps/mobile/analysis_options.yaml`: `prefer_const_constructors: true` unter `linter: rules:`.
- Bestehende Befunde im App-Paket ausschließlich mit `dart fix --apply --code=prefer_const_constructors` beheben (auf `origin/main` `2e3c6983`: laut `dart fix` 49 Fixes in 24 Dateien; davon bleiben 23 Dart-Dateien unter `test/` und `integration_test/`, keine unter `lib/`), dabei entstehende redundante innere `const` entfernen und formatieren.

Non-Goals: keine neue CI-Stufe, keine Prosa-Regel zu S7112 in der Mobile-Instruction, keine Analyzer-Ausnahmen oder `ignore`-Kommentare, keine Änderung an Toolchain, `pubspec.yaml`, Lockfiles, Goldens oder dem S3776-Check, keine Umgestaltung von Konstruktoren, Schlüsseln oder State.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Querschnitt der Entwicklungsprüfung ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung, dass der lokale App-Analyzer fehlende `const` an Aufrufen konstanter Konstruktoren meldet.

## Impact

Betroffen sind `apps/mobile/analysis_options.yaml` und Testcode in `apps/mobile/test` sowie `apps/mobile/integration_test`. Laufzeitverhalten, Darstellung, Motion, Datenverarbeitung und Privacy-Artefakte bleiben unverändert.
