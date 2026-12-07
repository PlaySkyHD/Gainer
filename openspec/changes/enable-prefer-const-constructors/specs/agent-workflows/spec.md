## ADDED Requirements

### Requirement: Konstante Konstruktoraufrufe lokal prüfen
Die Analyzer-Konfiguration der App SHALL die Lint-Regel `prefer_const_constructors` aktivieren, sodass `flutter analyze --fatal-infos` in `apps/mobile` jeden Aufruf eines konstanten Konstruktors ohne `const` außerhalb eines konstanten Kontexts meldet und fehlschlägt. Befunde werden behoben, nicht per Ausnahme oder `ignore` unterdrückt. Sonar bleibt verbindlich.

#### Scenario: Fehlendes const
- **GIVEN** eine analysierte App-Datei enthält `class Probe { const Probe(); }` und `Probe value = Probe();`
- **WHEN** der Agent in `apps/mobile` `flutter analyze --fatal-infos` ausführt
- **THEN** meldet der Analyzer `prefer_const_constructors` für diese Zeile und endet ungleich 0.

#### Scenario: Bestehender konstanter Kontext
- **GIVEN** derselbe Aufruf lautet `const Probe()` oder steht innerhalb eines bereits konstanten Ausdrucks ohne eigenes `const`
- **WHEN** der Agent `flutter analyze --fatal-infos` ausführt
- **THEN** meldet der Analyzer dafür keinen Befund und verlangt kein redundantes inneres `const`.

#### Scenario: Bestehender App-Stand ohne Befund
- **GIVEN** der App-Stand nach Aktivierung der Regel
- **WHEN** der Agent `flutter analyze --fatal-infos` und `dart fix --dry-run --code=prefer_const_constructors` ausführt
- **THEN** endet der Analyzer mit Exit 0 und `dart fix` bietet keine weiteren Fixes dieser Regel an.
