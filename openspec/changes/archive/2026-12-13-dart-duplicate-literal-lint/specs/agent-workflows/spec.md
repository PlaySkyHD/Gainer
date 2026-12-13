## MODIFIED Requirements

### Requirement: App-Konventionen als Prüfung
`tools/dart-complexity/lints.dart` SHALL in `apps/mobile/lib` Importgrenzen der Schichten, Material-Importe, direktes Kopieren und direkte Haptik, Schreibzugriffe auf synchronisierte Tabellen außerhalb des Sync-Codes, Sonar S3358, S107 mit Baseline, S1192 und unerreichbare Dateien melden und mit Exit 1 enden. Ausnahmen SHALL begründet im Werkzeug stehen; eine unnötige Ausnahme SHALL scheitern. `Verify-Mobile.ps1 -Phase FlutterChecks` SHALL die Prüfung ausführen.

#### Scenario: Domain importiert UI
- **GIVEN** eine Datei unter `apps/mobile/lib/domain` importiert eine Datei aus `lib/ui`
- **WHEN** `dart tools/dart-complexity/lints.dart apps/mobile` läuft
- **THEN** meldet es `layer_import` mit Datei und Zeile und endet mit Exit 1

#### Scenario: Neue Funktion mit acht Parametern
- **GIVEN** eine neue Funktion in `lib` mit acht Parametern, die nicht in `parameter_baseline.dart` steht
- **WHEN** die Prüfung läuft
- **THEN** meldet sie `max_parameters`; ein Eintrag der Baseline, der schrumpft, verlangt eine kleinere Zahl

#### Scenario: Dreimal dasselbe Literal
- **GIVEN** eine Datei unter `apps/mobile/lib` enthält dreimal `'… noch einmal ' 'versuchen.'`
- **WHEN** `dart tools/dart-complexity/lints.dart apps/mobile` läuft
- **THEN** meldet es `duplicate_literal` mit Datei, Zeile, Wert und Anzahl 3 und endet mit Exit 1; dreimal `'style'` meldet es nicht
