## ADDED Requirements

### Requirement: Konstante Deklarationen lokal prüfen
Die Analyzer-Konfiguration der App SHALL die Lint-Regel `prefer_const_declarations` aktivieren, sodass `flutter analyze --fatal-infos` in `apps/mobile` jede `final`-Variable mit konstantem Initialwert meldet und fehlschlägt. Befunde werden behoben, nicht per Ausnahme oder `ignore` unterdrückt. Sonar bleibt verbindlich.

#### Scenario: final statt const
- **GIVEN** eine analysierte App-Datei enthält in einer Funktion `final x = 1;`
- **WHEN** der Agent in `apps/mobile` `flutter analyze --fatal-infos` ausführt
- **THEN** meldet der Analyzer `prefer_const_declarations` für diese Zeile und endet ungleich 0; mit `const x = 1;` endet er ohne Befund mit Exit 0.

#### Scenario: Bestehender App-Stand ohne Befund
- **GIVEN** der App-Stand nach Aktivierung der Regel
- **WHEN** der Agent `flutter analyze --fatal-infos` und `dart fix --dry-run --code=prefer_const_declarations` ausführt
- **THEN** endet der Analyzer mit Exit 0 und `dart fix` bietet keine Fixes dieser Regel an.
