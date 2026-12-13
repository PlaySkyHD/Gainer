## ADDED Requirements

### Requirement: create-issue liest den nativen Status nach dem Anlegen
Nach dem Anlegen eines Issues SHALL create-issue den nativen Issue-Status über `read_issue.py` (Feld `status`) lesen und dessen Namen liefern. Projekt-Board-Einträge (`projectItems`) SHALL NOT als Beleg für den nativen Status dienen. Ist `status` `null`, SHALL create-issue den notwendigen Übergang an den höheren Aufrufer zurückgeben, statt selbst einen Status zu setzen.

#### Scenario: Status ist gesetzt
- **GIVEN** ein Agent hat mit create-issue ein Issue angelegt und GitHub hat ihm den nativen Status `Backlog` gegeben
- **WHEN** er den Status für seine Rückmeldung ermittelt
- **THEN** liest er ihn mit `read_issue.py <n> --repo <owner/repo>` und meldet `Backlog`, auch wenn `gh issue view --json projectItems` `[]` liefert

#### Scenario: Status ist nicht initialisiert
- **GIVEN** `read_issue.py` liefert für das neue Issue `status: null`
- **WHEN** create-issue sein Ergebnis zurückgibt
- **THEN** nennt es den fehlenden Status und gibt den Übergang nach Backlog an den höheren Aufrufer zurück, ohne aus `projectItems` auf „kein Status“ zu schließen
