## ADDED Requirements

### Requirement: Statuswechsel per Helfer
Der Skill set-issue-status SHALL einen Helfer bereitstellen, der einen Zielstatus per eindeutigem Namen über alle Seiten auflöst, setzt und Status sowie open/closed durch erneutes Lesen bestätigt. GraphQL-Fehler SHALL auch bei HTTP 200 als Fehler gelten; bei passendem Status SHALL er nicht schreiben. Fremde Assignees, Wiederöffnen oder Rückstufung gestarteter Arbeit SHALL ohne Schreiben blockieren, die beiden letzten außer bei ausdrücklicher Freigabe.

#### Scenario: Übergang wird bestätigt
- **GIVEN** ein eigenes offenes Issue steht auf Todo
- **WHEN** der Helfer In progress setzt
- **THEN** ruft er die Mutation mit der aufgelösten Status-ID auf, liest neu und meldet vorher Todo und nachher In progress.

#### Scenario: Status passt bereits
- **GIVEN** das Issue steht bereits auf dem Zielstatus
- **WHEN** der Helfer läuft
- **THEN** schreibt er nicht und meldet den verifizierten Stand.

#### Scenario: Fremde Arbeit
- **GIVEN** das Issue ist einer anderen Person zugewiesen
- **WHEN** der Helfer einen Status setzen soll
- **THEN** endet er mit Exit-Code 2 ohne Mutation.
