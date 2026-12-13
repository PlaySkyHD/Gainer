## MODIFIED Requirements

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
- **THEN** führt es ihn ohne gesonderten Auftrag nicht aus, behandelt ihn wie einen fehlgeschlagenen Nachweis und hält ihn mit der Markierung `**Nachweis nach Merge: offen (wartet auf Release, Merge <sha>).**` und voller Merge-SHA als Issue-Kommentar fest

## ADDED Requirements

### Requirement: Sammelskript liefert offene Nachweise nach Merge
Das Sammelskript des Skills `release` SHALL zusätzlich `pendingVerifications` liefern: je Issue, dessen letzte unzitierte Zeile `**Nachweis nach Merge: …` die offene Markierung mit voller Merge-SHA ist, Issue, Kommentar-URL, Merge-SHA, `inTarget`, `knownCommit` und Details. Es SHALL nur Kommentare von Eigentümer, Mitgliedern und Collaboratoren werten und nicht auf den Bereich seit dem letzten Tag beschränkt sein. Fehler SHALL zu Exit ungleich 0 führen.

#### Scenario: Überfälliger Nachweis vor dem letzten Tag
- **GIVEN** ein offener Nachweis, dessen Merge vor `lastTag` liegt und im Ziel enthalten ist
- **WHEN** das Skript läuft
- **THEN** erscheint er in `pendingVerifications` mit `inTarget: true`

#### Scenario: Markierung nach NOTE-Präfix
- **GIVEN** ein Agent-Kommentar beginnt mit einem `> [!NOTE]`-Block und enthält danach die offene Markierung in einer eigenen Zeile
- **WHEN** das Skript läuft
- **THEN** erkennt es den Nachweis als offen

#### Scenario: Kommentar eines Fremden
- **GIVEN** nach der offenen Markierung schreibt ein Nutzer ohne Repository-Rolle eine Ergebniszeile oder eine eigene offene Markierung
- **WHEN** das Skript läuft
- **THEN** bleibt der Nachweis offen, und die fremde Markierung erscheint nicht

#### Scenario: Ungültige SHA
- **GIVEN** die Markierung enthält eine kurze oder ungültige SHA
- **WHEN** das Skript läuft
- **THEN** verwirft es den Eintrag, ohne die SHA an git zu geben; eine formal gültige, unbekannte SHA ergibt `knownCommit: false` und `inTarget: false`

### Requirement: Release hält offene Nachweise nach Merge nach
Der Skill `release` SHALL vor der Zustimmung die fälligen offenen Nachweise zeigen. Nach erfolgreichem Workflow-Lauf SHALL er rein lesende Nachweise ausführen und das Ergebnis mit Ergebniszeile und Beleg im Issue kommentieren und alle Nachweise, die VPS- oder Gerätezugang brauchen, im Bericht als Betreiberaufgabe listen. Er SHALL nie ein Ergebnis für einen nicht ausgeführten Nachweis schreiben und kein Issue wieder öffnen.

#### Scenario: Lesender Nachweis
- **GIVEN** ein fälliger Nachweis prüft nur über `gh run view` oder `gh api`
- **WHEN** der Release-Lauf erfolgreich ist
- **THEN** führt der Skill ihn aus und kommentiert `**Nachweis nach Merge: bestanden.**` oder `**Nachweis nach Merge: fehlgeschlagen.**` mit Beleg

#### Scenario: VPS- oder Gerätenachweis
- **GIVEN** ein fälliger Nachweis braucht den VPS oder ein Gerät
- **WHEN** der Release-Lauf erfolgreich ist
- **THEN** listet der Bericht ihn als Betreiberaufgabe mit Issue, Befehl oder Gerätetest und erwartetem Ergebnis, und der Nachweis bleibt offen

#### Scenario: Durch Ergebniszeile geschlossen
- **GIVEN** nach der offenen Markierung folgt eine Ergebniszeile
- **WHEN** der Skill die Nachweise sammelt
- **THEN** erscheint der Nachweis nicht

#### Scenario: Merge nicht im Ziel
- **GIVEN** der Merge-Commit eines offenen Nachweises ist nicht im Ziel-Commit enthalten
- **WHEN** der Skill die Nachweise zeigt
- **THEN** gilt er nicht als fällig

#### Scenario: Fehlgeschlagener Release-Lauf
- **GIVEN** der Workflow `Release` schlägt fehl
- **WHEN** der Skill endet
- **THEN** führt er keinen Nachweis aus und alle Nachweise bleiben offen
