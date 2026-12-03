## ADDED Requirements

### Requirement: Nachweis nach Merge im Refinement
Ist ein Akzeptanzkriterium erst nach dem Merge prüfbar, SHALL das Refinement es als **Nachweis nach Merge** mit Befehl, erwartetem Ergebnis und Vorgehen bei Fehlschlag festhalten. Alle übrigen Kriterien SHALL vor dem Merge geprüft werden.

#### Scenario: Neuer workflow_dispatch-Workflow
- **GIVEN** ein Issue führt einen neuen Workflow mit Auslöser `workflow_dispatch` ein, den GitHub nur vom Default-Branch startet
- **WHEN** das Refinement den Live-Lauf als Akzeptanzkriterium festschreibt
- **THEN** hält es ihn als Nachweis nach Merge mit Befehl, erwartetem Ergebnis und Vorgehen bei Fehlschlag fest

### Requirement: Nachweis nach Merge in der Delivery
`pr-delivery` SHALL einen im Issue festgehaltenen Nachweis nach Merge direkt nach bestätigtem Merge ausführen, das Ergebnis mit Run-URL als Issue-Kommentar festhalten und im Abschluss melden. Bei Fehlschlag SHALL es das Issue ohne Auftrag nicht wieder öffnen, sondern einen Blocker an den Aufrufer geben. Der Nachweis SHALL nicht als Deployment gelten.

#### Scenario: Delivery nach dem Merge
- **GIVEN** das gelieferte Issue enthält einen Nachweis nach Merge und der PR ist gemergt
- **WHEN** `pr-delivery` den Merge bestätigt hat
- **THEN** führt es den Nachweis aus, kommentiert das Ergebnis mit Run-URL im Issue und meldet es im Abschluss

#### Scenario: Fehlgeschlagener Nachweis
- **GIVEN** der Nachweis nach Merge schlägt fehl
- **WHEN** `pr-delivery` das Ergebnis auswertet
- **THEN** öffnet es das Issue ohne Auftrag nicht wieder und gibt den Befund als Blocker an den Aufrufer

#### Scenario: Merge ohne Deployment-Auftrag
- **GIVEN** `merge-pull-request` löst ohne gesonderten Auftrag kein Deployment aus
- **WHEN** das Issue einen Nachweis nach Merge enthält
- **THEN** gilt dieser nicht als Deployment, und `pr-delivery` führt ihn aus
