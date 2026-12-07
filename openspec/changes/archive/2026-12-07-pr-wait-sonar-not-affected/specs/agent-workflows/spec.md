## ADDED Requirements

### Requirement: Sonar-Nichtbetroffenheit im PR-Bericht
`scripts/pr_wait.py` SHALL die Info-Zeile `Sonar: not expected, no Sonar workflow or check on <sha7>` ausgeben, wenn am Head weder ein Sonar-Workflow lief noch ein Sonar-Check existiert und keine Checks oder Suites mehr laufen oder fehlen. Die Zeile SHALL das Verdikt nicht ändern. read-sonar-issues SHALL das Verdikt `ready` mit dieser Zeile als Beleg der Nichtbetroffenheit nennen; merge-gate SHALL dafür nur auf read-sonar-issues verweisen.

#### Scenario: Kein Sonar-Workflow und alle Checks fertig
- **GIVEN** ein offener PR, an dessen Head alle Checks grün abgeschlossen sind und weder `sonar-backend.yml` noch `sonar-app.yml` lief noch ein Sonar-Check existiert
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` und der Bericht enthält genau die Info-Zeile `Sonar: not expected, no Sonar workflow or check on <sha7>`

#### Scenario: Checks laufen noch
- **GIVEN** ein offener PR ohne erwartetes Sonar-Projekt, an dessen Head noch Checks laufen oder noch keine Checks gemeldet sind
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` und der Bericht enthält keine Zeile `Sonar: not expected`
