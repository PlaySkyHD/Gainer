# Proposal

## Why

In PR #759 (Issue #752) blieb `flutter analyze` grün; erst Sonar `playskyhd_gainer_app` meldete zweimal `dart:S3962` („Use 'const' for final variables initialized to a constant value“) in `caffeine_history_chart.dart`. Der Fix kostete einen neuen Head, einen weiteren CI-/Sonar-Lauf und eine zusätzliche Review-Runde. `apps/mobile/analysis_options.yaml` aktiviert `prefer_const_declarations` nicht, und `flutter_lints` nimmt die Regel nicht auf. Der vorhandene Analyzer-Schritt `flutter analyze --fatal-infos` erkennt den Fall deshalb nicht.

## What Changes

- `apps/mobile/analysis_options.yaml`: `prefer_const_declarations: true` unter `linter: rules:`, alphabetisch nach `prefer_const_constructors`.
- Bestehende Befunde im App-Paket mit `dart fix --apply --code=prefer_const_declarations` beheben. Auf `origin/main` `010cccaa` meldet der Dry-Run 81 Fixes in 35 Dart-Dateien: 80 unter `test/`, 1 unter `integration_test/`, keine unter `lib/`. Danach formatieren.

Non-Goals: keine weiteren Lint-Regeln, keine neue CI-Stufe, keine Prosa-Regel zu S3962 in der Mobile-Instruction, keine Analyzer-Ausnahmen oder `ignore`-Kommentare, keine Änderung an Sonar-Konfiguration, Toolchain, `pubspec.yaml`, Lockfiles oder Goldens.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Querschnitt der Entwicklungsprüfung ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung, dass der lokale App-Analyzer `final`-Variablen mit konstantem Initialwert meldet.

## Impact

Betroffen sind `apps/mobile/analysis_options.yaml` und Testcode in `apps/mobile/test` sowie `apps/mobile/integration_test`. Laufzeitverhalten, Darstellung, Motion, Datenverarbeitung und Privacy-Artefakte bleiben unverändert.
