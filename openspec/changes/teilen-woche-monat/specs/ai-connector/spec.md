## ADDED Requirements

### Requirement: Teilen-Links für Woche und Monat über den Connector

`create_share_link` SHALL neben `workout` und `day` die Arten `week` (mit `date` als Montag einer abgeschlossenen Woche) und `month` (mit `date` als Erstem eines abgeschlossenen Monats) annehmen, mit denselben Regeln und Fehlern wie die REST-API und der Bestätigung vor dem Veröffentlichen. Die Zusammenfassung MUST die Art „Woche“ bzw. „Monat“ nennen. Ein Zeitraum nur mit Daten eines anderen Kontos MUST als leer gelten.

#### Scenario: Woche teilen mit Bestätigung
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat in der Woche ab 30. November 2026 trainiert
- **WHEN** der Assistent `create_share_link` mit `kind = week` und `date = 2026-11-30` zuerst ohne und dann mit dem Token aufruft
- **THEN** nennt der erste Aufruf die Art „Woche“ und ein Token ohne Link, und erst der zweite erstellt den Link

#### Scenario: Monat eines anderen Kontos
- **GIVEN** nur Nutzer A hat im November 2026 Daten, Nutzer B ist verbunden
- **WHEN** der Assistent von Nutzer B `create_share_link` mit `kind = month` und `date = 2026-11-01` aufruft
- **THEN** entsteht kein Link und das Ergebnis meldet, dass der Zeitraum nichts zu teilen hat
