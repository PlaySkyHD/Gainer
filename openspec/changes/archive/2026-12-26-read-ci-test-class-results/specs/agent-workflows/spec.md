## ADDED Requirements

### Requirement: CI-Beleg für einzelne Backend-Testklassen
Nennt das Issue oder eine Task bestimmte Backend-Tests als CI-Beleg, SHALL `pr-delivery` deren Ergebnis mit `scripts/ci_test_results.py <pr> <Klasse>` lesen. Das Skript SHALL den CI-Lauf über den Head-SHA des PRs bestimmen und je Ergebnis der Klasse nur Name und Ausgang als JSON-Zeichenkette ausgeben. Als Beleg SHALL nur Exit 0 gelten, wenn die Ausgabe den aktuellen Head und jeden genannten Test zeigt; Exit 1 ist ein Befund, Exit 2 heißt unbekannt.

#### Scenario: Alle Tests der Klasse bestanden
- **GIVEN** der CI-Lauf am PR-Head hat das Artefakt `test-reports`, und jedes Ergebnis der Klasse ist `Passed`
- **WHEN** `python3 scripts/ci_test_results.py <pr> <Klasse>` läuft
- **THEN** nennt es Head-SHA, Lauf, Versuch und jedes Ergebnis, bei datengetriebenen Tests je Zeile, und endet mit Exit 0

#### Scenario: Übersprungener oder fehlender Test bei grünem Job
- **GIVEN** der Job „Backend build and test“ ist grün, aber ein Test der Klasse ist `NotExecuted`, oder die Klasse hat kein Ergebnis
- **WHEN** das Skript läuft
- **THEN** endet es mit Exit 1, und `pr-delivery` behandelt das als Befund

#### Scenario: Klassenname in zwei Projekten
- **GIVEN** zwei Testprojekte haben Ergebnisse einer Klasse mit demselben Namen in verschiedenen Namespaces
- **WHEN** das Skript nur mit dem Klassennamen läuft
- **THEN** nennt es beide vollen Namen und endet mit Exit 2

#### Scenario: Bericht nicht lesbar
- **GIVEN** zum PR-Head gibt es keinen CI-Lauf, das Artefakt fehlt oder ist abgelaufen, oder ein Bericht ist kein gültiges XML oder enthält eine DOCTYPE-Angabe
- **WHEN** das Skript läuft
- **THEN** gibt es kein Ergebnis aus, endet mit Exit 2, und `pr-delivery` wertet den Beleg als unbekannt
