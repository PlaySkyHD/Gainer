## ADDED Requirements

### Requirement: Sonar S3776 für Mobile-Dart lokal prüfen
Das Repository SHALL mit `scripts/check_dart_cognitive_complexity.py` und dem gepinnten Werkzeugpaket `tools/dart-complexity` jede Deklaration in nicht generierten Dart-Dateien unter `apps/mobile/lib` mit kognitiver Komplexität über 15 vor dem Push melden. `Verify-Mobile.ps1 -Phase FlutterChecks` SHALL die Werkzeugtests und den Check für das ganze `lib` ausführen. Sonar bleibt verbindlich.

#### Scenario: Grenze 15
- **GIVEN** eine geänderte Datei unter `apps/mobile/lib` enthält eine Funktion mit 15 flachen `if` und eine mit 16
- **WHEN** der Agent `python3 scripts/check_dart_cognitive_complexity.py` ausführt
- **THEN** meldet der Check nur die zweite mit Datei, Zeile, Name und Score 16 und endet mit Exit 1.

#### Scenario: Regression aus PR #681
- **GIVEN** `MobileAuthController._openAccount` im Stand `22f181c0` und im Stand `f453af80`
- **WHEN** die Werkzeugtests laufen
- **THEN** misst der Check 19 und meldet einen Verstoß beziehungsweise bleibt beim Stand mit 13 grün.

#### Scenario: Lokale Änderungen
- **GIVEN** seit `origin/main` geänderte Dart-Dateien in Commits, im Index, im Arbeitsbaum und eine neue ungetrackte Datei, eine umbenannte und eine gelöschte Datei
- **WHEN** der Agent den Check ohne Option ausführt
- **THEN** prüft er den aktuellen Inhalt aller geänderten und neuen Dateien unter dem neuen Namen, liest gelöschte nicht und nennt die Anzahl geprüfter Dateien; ohne Auswahl meldet er „0 Dateien geprüft“ mit Exit 0.

#### Scenario: Generierter Code
- **GIVEN** geänderte Dateien `*.g.dart` oder unter einem Verzeichnis `generated`
- **WHEN** der Check läuft
- **THEN** bleiben sie wie in `sonar-app.yml` ungeprüft.

#### Scenario: Werkzeugfehler
- **GIVEN** eine ausgewählte Datei mit Syntaxfehler, mit Kommentar `// cognitive_complexity:ignore`, ein Symlink aus `lib` heraus, eine unbekannte `--base` oder ein fehlendes Dart-Setup
- **WHEN** der Check läuft
- **THEN** endet er mit Exit 2 und nennt die Ursache, statt grün zu melden oder auf `--all` auszuweichen.

#### Scenario: Ganzes lib ohne Git-Historie
- **GIVEN** ein flacher Checkout ohne `origin/main`
- **WHEN** `Verify-Mobile.ps1 -Phase FlutterChecks` den Check mit `--all` aufruft
- **THEN** prüft er alle nicht generierten Dart-Dateien unter `apps/mobile/lib`, und ein Verstoß oder Fehler bricht die Phase ab.
