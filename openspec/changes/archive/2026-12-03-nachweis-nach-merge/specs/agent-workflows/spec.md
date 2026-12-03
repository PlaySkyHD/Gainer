## ADDED Requirements

### Requirement: Nachweis nach Merge im Refinement
Ist ein Akzeptanzkriterium erst nach dem Merge prüfbar, SHALL das Refinement es als **Nachweis nach Merge** mit Befehl, erwartetem Ergebnis und Vorgehen bei Fehlschlag festhalten. Alle übrigen Kriterien SHALL vor dem Merge geprüft werden.

#### Scenario: Neuer workflow_dispatch-Workflow
- **GIVEN** ein Issue führt einen neuen Workflow mit Auslöser `workflow_dispatch` ein, den GitHub nur vom Default-Branch startet
- **WHEN** das Refinement den Live-Lauf als Akzeptanzkriterium festschreibt
- **THEN** hält es ihn als Nachweis nach Merge mit Befehl, erwartetem Ergebnis und Vorgehen bei Fehlschlag fest

### Requirement: Nachweis nach Merge in der Delivery
`pr-delivery` SHALL einen im Issue festgehaltenen Nachweis nach Merge direkt nach bestätigtem Merge ausführen, das Ergebnis mit Run-URL als Issue-Kommentar festhalten und im Abschluss melden. Bei Fehlschlag SHALL es das Issue ohne Auftrag nicht wieder öffnen, sondern einen Blocker an den Aufrufer geben. Ein nur prüfender Nachweis SHALL nicht als Deployment gelten; deployt, veröffentlicht oder ändert er Daten, SHALL er einen gesonderten Auftrag brauchen.

#### Scenario: Delivery nach dem Merge
- **GIVEN** das gelieferte Issue enthält einen Nachweis nach Merge und der PR ist gemergt
- **WHEN** `pr-delivery` den Merge bestätigt hat
- **THEN** führt es den Nachweis aus, kommentiert das Ergebnis mit Run-URL im Issue und meldet es im Abschluss

#### Scenario: Fehlgeschlagener Nachweis
- **GIVEN** der Nachweis nach Merge schlägt fehl
- **WHEN** `pr-delivery` das Ergebnis auswertet
- **THEN** öffnet es das beim Merge geschlossene Issue ohne Auftrag nicht wieder, hält den Fehlschlag im Issue-Kommentar und im Laufdatensatz fest und gibt den Befund als Blocker an den Aufrufer und überspringt die Parent-Prüfung

#### Scenario: Merge ohne Deployment-Auftrag
- **GIVEN** `merge-pull-request` löst ohne gesonderten Auftrag kein Deployment aus
- **WHEN** das Issue einen Nachweis nach Merge enthält
- **THEN** gilt ein nur prüfender Nachweis nicht als Deployment, und `pr-delivery` führt ihn aus

#### Scenario: Nachweis mit Deployment
- **GIVEN** der festgehaltene Nachweis nach Merge startet `deploy.yml` oder einen TestFlight-Upload
- **WHEN** `pr-delivery` ihn nach dem Merge ausführen will
- **THEN** führt es ihn ohne gesonderten Auftrag nicht aus und behandelt ihn wie einen fehlgeschlagenen Nachweis

### Requirement: Nachweis nach Merge im Delivery-Abschluss
Ein im Issue festgehaltener, nur prüfender Nachweis nach Merge SHALL zum Auftrag von `deliver-issue` gehören. `deliver-issue` SHALL dessen Ergebnis mit Run-URL im Bericht nennen. Schlägt der Nachweis fehl, SHALL es `merged` und `blocked` getrennt ausweisen und kein `delivered` melden.

#### Scenario: Bericht mit fehlgeschlagenem Nachweis
- **GIVEN** `pr-delivery` meldet nach dem Merge einen fehlgeschlagenen Nachweis nach Merge als Blocker
- **WHEN** `deliver-issue` seinen Abschluss berichtet
- **THEN** nennt der Bericht das Ergebnis mit Run-URL, weist `merged` und `blocked` getrennt aus und meldet kein `delivered`
