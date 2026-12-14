## ADDED Requirements

### Requirement: Done nur nach gemergtem verknüpftem PR
`set_issue_status.py` SHALL einen Übergang in einen Status der Kategorie `completed` (Done) mit Exit 2 und ohne Schreiben ablehnen, wenn mindestens ein schließend verknüpfter PR offen ist und keiner gemergt wurde. Nur `--allow-unmerged` SHALL das bei ausdrücklichem Auftrag erlauben. Ohne verknüpften PR, mit gemergtem PR oder bei einem anderen schließenden Status SHALL das bisherige Verhalten gelten.

#### Scenario: Offener PR blockiert Done
- **GIVEN** ein eigenes offenes Issue, dessen einziger schließend verknüpfter PR #<n> offen ist
- **WHEN** `set_issue_status.py --status Done` ohne `--allow-unmerged` läuft
- **THEN** endet es mit Exit 2 ohne Mutation, und die Meldung nennt PR #<n> und `--allow-unmerged`

#### Scenario: Gemergter PR, kein PR oder Freigabe erlauben Done
- **GIVEN** ein verknüpfter PR ist gemergt, es gibt keinen verknüpften PR oder `--allow-unmerged` ist gesetzt
- **WHEN** `set_issue_status.py --status Done` läuft
- **THEN** setzt es Done wie bisher und bestätigt den Übergang durch erneutes Lesen

#### Scenario: Not planned bei offenem PR bleibt erlaubt
- **GIVEN** ein schließend verknüpfter PR ist offen
- **WHEN** `set_issue_status.py --status "Not planned"` läuft
- **THEN** blockiert die neue Prüfung nicht
