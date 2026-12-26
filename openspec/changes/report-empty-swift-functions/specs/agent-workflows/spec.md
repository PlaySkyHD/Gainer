## ADDED Requirements

### Requirement: Lokale Prüfung von Sonar swift:S1186
`scripts/check_ios_sources.py` SHALL jede `func` mit einem Rumpf nur aus Leerraum in den Swift-Dateien der iOS-App außer `*.g.swift` mit Datei, Zeile der öffnenden Klammer und Abhilfe melden und mit Exit 1 enden. Ein Kommentar im Rumpf SHALL genügen. `init`, `deinit`, Closures und Protokollanforderungen SHALL es nicht melden. `.agents/instructions/ios.instructions.md` SHALL Regel und Abhilfe nennen.

#### Scenario: Leere Funktion
- **GIVEN** eine Swift-Datei der App enthält `func a() {}`
- **WHEN** `python3 scripts/check_ios_sources.py` läuft
- **THEN** nennt die Ausgabe Datei, Zeile und `swift:S1186`, und der Exit-Code ist 1

#### Scenario: Begründete oder ausgenommene leere Rümpfe
- **GIVEN** eine `func` mit Kommentar im Rumpf, ein `init() {}` und eine `func` mit Code im Rumpf und `{}` als Defaultwert eines Parameters
- **WHEN** das Skript läuft
- **THEN** meldet es keine dieser Stellen
