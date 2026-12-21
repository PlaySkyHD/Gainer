## ADDED Requirements

### Requirement: Lesender offener Nachweis im Issue-Body
Hält `pr-delivery` einen Nachweis nach Merge als offen fest und kann ihn der Agent vollständig lesend ausführen, SHALL es den Lesebefehl zusätzlich wörtlich in den Abschnitt „Nachweis nach Merge“ des Issue-Bodys übernehmen, mit `<run-id>` als Platzhalter für die Run-ID. Ist nur ein Teil lesend ausführbar, SHALL es nichts in den Body übernehmen. Der Skill `release` SHALL Lesebefehle weiterhin nur ausführen, wenn der Issue-Body denselben Befehl nennt.

#### Scenario: Lesbarer Nachweis wartet auf Release
- **GIVEN** ein offener Nachweis nach Merge nennt `gh run view <run-id> --log` und als Ausführenden den Agent lesend
- **WHEN** `pr-delivery` ihn nach dem Merge mit der offenen Markierung festhält
- **THEN** steht der Befehl wörtlich mit `<run-id>` im Abschnitt „Nachweis nach Merge“ des Issue-Bodys, und `release` kann ihn nach erfolgreichem Lauf ausführen

#### Scenario: Befehl nur im Kommentar
- **GIVEN** ein offener Nachweis nennt einen Lesebefehl nur im Markierungskommentar, nicht im Issue-Body
- **WHEN** `release` die fälligen Nachweise nachhält
- **THEN** führt er den Befehl nicht aus, und der Nachweis bleibt Betreiberaufgabe

#### Scenario: Teilweise lesbarer Nachweis
- **GIVEN** ein offener Nachweis besteht aus `gh run view <run-id> --log` und einer Prüfung auf dem VPS
- **WHEN** `pr-delivery` ihn nach dem Merge mit der offenen Markierung festhält
- **THEN** übernimmt es keinen Befehl in den Issue-Body, und der ganze Nachweis bleibt Betreiberaufgabe, bis jemand seine Ergebniszeile kommentiert
