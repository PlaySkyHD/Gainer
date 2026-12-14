## ADDED Requirements

### Requirement: Sonar-Regeln für C# im lokalen Build
Die Projekte unter `src/` SHALL mit dem Analyzer `SonarAnalyzer.CSharp` in einer zentral gepinnten Version bauen; Testprojekte SHALL ihn nicht einbinden. `.editorconfig` SHALL S3776, S1479, S3358, S1994 und S1144 auf `warning` setzen und jede `csharpsquid`-Ausnahme aus `ci.yml` als dateibezogenen Abschnitt mit `none` und Grund führen. Ein Test unter `tests/skills/` SHALL beide Ausnahmelisten vergleichen.

#### Scenario: Verschachtelter Bedingungsausdruck in einem with-Initialisierer
- **GIVEN** eine Methode unter `src/` gibt in einem Zweig eines Bedingungsausdrucks `unit with { … = x is null ? null : y }` zurück
- **WHEN** `dotnet build Gainer.slnx` läuft
- **THEN** bricht der Build mit S3358 ab, bevor das Sonar-Gate den Fall meldet

#### Scenario: Ausnahme nur in ci.yml
- **GIVEN** `ci.yml` führt eine `csharpsquid`-Ausnahme für eine Datei, die in `.editorconfig` keinen Abschnitt mit dieser Regel auf `none` hat
- **WHEN** `python3 -m unittest tests/skills/test_sonar_exclusions_mirror.py` läuft
- **THEN** schlägt der Test fehl und nennt Regel und Pfad der fehlenden Seite

#### Scenario: Befund in einer Testklasse
- **GIVEN** eine Klasse unter `tests/` enthält einen verschachtelten Bedingungsausdruck
- **WHEN** `dotnet build Gainer.slnx` läuft
- **THEN** meldet der Build dafür keinen Sonar-Befund, weil Testprojekte den Analyzer nicht einbinden
