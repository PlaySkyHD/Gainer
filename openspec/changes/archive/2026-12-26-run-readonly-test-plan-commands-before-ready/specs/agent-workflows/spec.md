## ADDED Requirements

### Requirement: Lesende Prüfplan-Befehle vor ready ausführen
Das Refinement SHALL jeden kurzen, nur lesenden Befehl des Prüfplans vor `ready` einmal ausführen und Syntax- und Optionsfehler beheben. Ein Ergebnis, das nur wegen der fehlenden Umsetzung abweicht, SHALL kein Fehler sein. Alle übrigen Befehle (schreibend, lang laufend, hier nicht verfügbar oder erst nach der Umsetzung möglich) SHALL es nicht ausführen, sondern im Prüfplan mit „nicht ausgeführt“ und Grund kennzeichnen. Regel in `refinement-readiness.md`.

#### Scenario: Ungültige Option im Prüfplan
- **GIVEN** ein Prüfplan enthält `git grep -n -x 'platform = "linux"' -- pyproject.toml`
- **WHEN** das Refinement den Befehl vor `ready` ausführt und er mit Exit 129 und „unknown switch“ endet
- **THEN** ersetzt es ihn durch einen gültigen Befehl wie `git grep -n -E '^platform = "linux"$' -- pyproject.toml` und führt diesen aus

#### Scenario: Treffer entsteht erst durch die Umsetzung
- **GIVEN** ein Prüfplan sucht mit `git grep` einen Text, den erst die Umsetzung einfügt
- **WHEN** der Befehl vor `ready` mit Exit 1 ohne Fehlermeldung endet
- **THEN** bleibt er unverändert im Prüfplan

#### Scenario: Schreibender oder langer Befehl
- **GIVEN** ein Prüfplan enthält einen Befehl, der Daten schreibt oder eine ganze Testsuite startet
- **WHEN** das Refinement den Prüfplan abschließt
- **THEN** führt es ihn nicht aus und kennzeichnet ihn mit „nicht ausgeführt“ und Grund
