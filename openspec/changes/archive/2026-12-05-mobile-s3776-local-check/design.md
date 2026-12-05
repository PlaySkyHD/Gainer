# Design

## Kontext

Das refinete Issue #682 legt Werkzeug, Versionen, CLI-Vertrag und Integration fest. Kalibrierung am 05.12.2026: `_openAccount` 19 an `22f181c0`, 13 an `f453af80`; 370 Dateien unter `apps/mobile/lib` ohne Wert über 15.

## Entscheidungen

- **AST-Paket statt Tokenizer.** `cognitive_complexity 2.1.0` über die öffentliche `ComplexityAnalyzer.analyzeCode`-API; keine kopierte Metrik. Das Paket parst tolerant (Syntaxfehler ergäbe Score 0), daher parst der Treiber vorher mit `parseString` und `throwIfDiagnostics` und meldet Fehler.
- **Suppression verboten.** Kommentare `// cognitive_complexity:ignore…` würden Deklarationen still auslassen; der Treiber prüft die echten Kommentar-Tokens und meldet einen Fehler. Text in Strings zählt nicht.
- **Grenze im Treiber.** `maxScore = 15` steht im Dart-Treiber, damit die echten Dart-Tests 15 grün und 16 rot belegen; Python prüft die Antwort zusätzlich auf Werte über 15.
- **Datenfluss.** Python wählt und liest die Dateien, schickt `{"files": [{path, source}]}` per stdin an `dart check.dart` (cwd Tool-Paket, ohne implizites `pub get`) und validiert die JSON-Antwort einschließlich der Dateianzahl. Fehler dominieren Verstöße.
- **Auswahl.** Basis und HEAD werden per `git cat-file --batch-check` über stdin aufgelöst, dann `git diff --name-only -z --diff-filter=ACMRT <merge-base> -- apps/mobile/lib` (Commits, Index, Arbeitsbaum) plus `git ls-files --others --exclude-standard -z`. `--all` läuft ohne Git über das Dateisystem. Jeder Pfad muss per realpath innerhalb `apps/mobile/lib` liegen.
- **Fixtures.** Der Regressionsfall liegt als Auszug der Methode `_openAccount` mit Herkunfts-SHA und Zeilen in `test/fixtures/*.dart.txt`; keine `.dart`-Endung, damit Analyzer und Sonar die bewusst komplexen Auszüge nicht als Code werten. Schwellen-Fixtures erzeugen die Tests im Code.
- **CI.** Der bestehende Job `flutter-checks` ruft `Verify-Mobile.ps1 -Phase FlutterChecks` auf; dort `dart pub get --enforce-lockfile`, `dart test` und `--all` mit dem SDK-bin vorn im PATH. Die Python-Tests laufen in der Skill-CI ohne Dart mit einem Fake-Treiber.

## Risiken

- Keine vollständige Sonar-Parität (Rekursion, Feld-Lambdas): Sonar bleibt verbindlich; die Grenzen stehen in Instruction und README.
- Paket-Upgrades können die Metrik ändern: die Kalibrierungstests mit festen Werten schlagen dann fehl.
