## ADDED Requirements

### Requirement: App-Tests bleiben trotz Flutter-Migration analysiert
`apps/mobile/analysis_options.yaml` SHALL `ios/**` wörtlich unter `analyzer.exclude` enthalten, sodass die `AnalysisOptionsMigration` von `flutter pub get` die Datei nicht ändert. Weil `test/analysis_options.yaml` die Muster relativ zu `test/` erbt, SHALL kein Verzeichnis unter `apps/mobile/test/` `ios` heißen; Tests zu iOS-Dateien liegen etwa unter `test/ios_privacy/`.

#### Scenario: pub get ändert die Analyzer-Konfiguration nicht
- **GIVEN** ein frischer Worktree mit unveränderter `apps/mobile/analysis_options.yaml`
- **WHEN** der Agent in `apps/mobile` `flutter pub get` ausführt
- **THEN** ist `git status --short apps/mobile` leer

#### Scenario: Typfehler unter dem iOS-Testordner wird gemeldet
- **GIVEN** eine Datei `apps/mobile/test/ios_privacy/zz_probe.dart` mit `int x = 'a';` nach `flutter pub get`
- **WHEN** der Agent `flutter analyze --no-pub test/ios_privacy` ausführt
- **THEN** meldet der Analyzer mindestens ein Issue für diese Datei

#### Scenario: Kein Testordner heißt ios
- **GIVEN** der App-Stand
- **WHEN** der Agent `find apps/mobile/test -type d -name ios` ausführt
- **THEN** ist die Ausgabe leer
