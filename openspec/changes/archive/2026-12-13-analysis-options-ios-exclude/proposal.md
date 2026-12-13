# Proposal

## Why

Das gepinnte Flutter 3.47.7 führt bei jedem `flutter pub get` die `AnalysisOptionsMigration` aus (`packages/flutter_tools/lib/src/migrations/analysis_options_migration.dart`). Sie verlangt `ios/**` wörtlich unter `analyzer.exclude`, sobald `ios/` existiert, und hängt den Eintrag sonst an. Die engeren Muster `ios/.symlinks/**` und `ios/Pods/**` zählen nicht. Jeder Agent und jeder CI-Lauf hat danach eine geänderte `apps/mobile/analysis_options.yaml`. `test/analysis_options.yaml` erbt die Muster relativ zu `test/`, sodass `ios/**` den Ordner `test/ios` und damit `privacy_manifest_test.dart` aus der Analyse nimmt (#957).

## What Changes

- `apps/mobile/analysis_options.yaml` schließt `ios/**` selbst aus; `ios/.symlinks/**` und `ios/Pods/**` entfallen, weil `ios/**` sie umfasst. Der Kommentar nennt die Migration und die Folge für Testordner.
- `apps/mobile/test/ios/` heißt `apps/mobile/test/ios_privacy/`. Der Test liest seine Plists relativ zu `apps/mobile` und bleibt inhaltlich unverändert.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass `flutter pub get` die Analyzer-Konfiguration der App nicht ändert und alle App-Tests analysiert bleiben.

## Impact

- Betroffen: `apps/mobile/analysis_options.yaml`, Umbenennung von `apps/mobile/test/ios/privacy_manifest_test.dart`. Unter `apps/mobile/ios/` liegt kein Dart-Code; der breitere Exclude verbirgt keinen analysierten Code.
- `apps/mobile/tool/test_shard.py` sammelt Tests über `rglob("*_test.dart")` und braucht keine Anpassung.
- Security und Datenschutz: keine Auswirkung, Privacy Manifeste bleiben unverändert. Breaking Changes: keine.
- Non-Goals: keine Änderung an CI-Workflows, am Testinhalt oder an Lint-Regeln.
