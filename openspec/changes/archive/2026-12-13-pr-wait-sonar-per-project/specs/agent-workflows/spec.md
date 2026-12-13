## ADDED Requirements

### Requirement: Sonar-Nichtbetroffenheit je Projekt im PR-Bericht
`scripts/pr_wait.py` SHALL `Sonar <key>: not expected, no Sonar job or check on <sha7>` als Info je Projekt ohne Sonar-Job und -Check ausgeben, wenn ein anderes Projekt erwartet ist und keine Checks mehr laufen oder fehlen; ohne Änderung des Verdikts und ohne Zeile `Sonar: not expected`. read-sonar-issues SHALL diese Zeile als Beleg der Nichtbetroffenheit des Projekts nennen.

#### Scenario: Nur ein Projekt analysiert, alle Checks fertig
- **GIVEN** ein offener PR, an dessen Head alle Checks grün abgeschlossen sind, nur der Backend-Sonar-Job lief und das Backend-Gate OK ist
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready`, der Bericht enthält die Info `Sonar playskyhd_gainer_app: not expected, no Sonar job or check on <sha7>` und keine Zeile `Sonar: not expected`

#### Scenario: Nur ein Projekt analysiert, Checks laufen noch
- **GIVEN** ein offener PR mit nur einem erwarteten Sonar-Projekt, an dessen Head noch Checks laufen
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` und der Bericht enthält keine Zeile mit `not expected`
