# Spec Delta

## MODIFIED Requirements

### Requirement: Bestätigung vor Ändern und Löschen

Tools, die Bestehendes ändern oder löschen, MUST als `destructiveHint` markiert sein und MUST vor dem Schreiben die Zustimmung des Nutzers einholen. Unterstützt der Client MRTR mit Elicitation, SHALL der Server direkt fragen. Sonst oder nach abgebrochener oder unbeantworteter Rückfrage MUST der Aufruf ohne Änderung eine Vorschau und ein 5 Minuten gültiges, an Nutzer, Tool und Argumente gebundenes Token liefern. Ablehnung, abgelaufenes oder unpassendes Token MUST ohne Änderung enden.

#### Scenario: Löschen in zwei Schritten
- **GIVEN** Nutzer A hat heute den Eintrag „Skyr, 200 g“ und der Client unterstützt kein MRTR
- **WHEN** die verbundene App `delete_nutrition_entry` für diesen Eintrag aufruft
- **THEN** bleibt der Eintrag erhalten und das Ergebnis nennt die Vorschau und ein Bestätigungstoken
- **AND** erst der Aufruf mit demselben Eintrag und dem Token löscht ihn
- **AND** das Token für einen anderen Eintrag oder eines von Nutzer B löscht nichts

#### Scenario: Bestätigung per Elicitation
- **GIVEN** der Client unterstützt MRTR und Elicitation
- **WHEN** die verbundene App `delete_nutrition_entry` aufruft und der Nutzer im Client ablehnt
- **THEN** bleibt der Eintrag erhalten und das Ergebnis enthält kein Token; stimmt er zu, wird er gelöscht

#### Scenario: Abgebrochene Rückfrage
- **GIVEN** der Client meldet MRTR und Elicitation, kann die Rückfrage aber nicht anzeigen und antwortet mit `cancel`
- **WHEN** die verbundene App `log_water` mit einer neuen Tagesmenge aufruft
- **THEN** bleibt die Menge unverändert und das Ergebnis nennt die Vorschau und ein Bestätigungstoken
- **AND** erst der Aufruf mit denselben Argumenten und dem Token speichert die neue Menge
- **AND** das Log nennt nur das Tool, die Art der Antwort und ob die Rückfrage noch gilt, nicht den Inhalt der Rückfrage

#### Scenario: Zustimmung zu einer abgelaufenen Rückfrage
- **GIVEN** der Client unterstützt MRTR und Elicitation
- **WHEN** der Nutzer einer Rückfrage zustimmt, die abgelaufen ist oder nicht mehr zum aktuellen Stand passt
- **THEN** ändert sich nichts und das Ergebnis nennt Vorschau, Token und den Hinweis, dass die vorige Bestätigung nicht mehr gilt
