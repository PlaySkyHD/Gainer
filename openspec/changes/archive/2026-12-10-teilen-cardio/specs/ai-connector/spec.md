## ADDED Requirements

### Requirement: Teilen-Links für Cardio über den Connector

`create_share_link` SHALL die Art `cardio` mit `cardioSessionId` (aus `list_cardio_sessions`) mit denselben Regeln und Fehlern wie die REST-API und der Bestätigung vor dem Veröffentlichen annehmen. Die Zusammenfassung MUST die Art „Cardio“ und bei einer Einheit mit Strecke „Start und Ziel sind auf 200 m verdeckt“ nennen. `list_share_links` MUST `cardioSessionId` liefern. Eine Einheit eines anderen Kontos MUST als nicht gefunden gelten.

#### Scenario: Lauf teilen mit Bestätigung
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat einen Lauf mit Strecke, Nutzer B ist ebenfalls verbunden
- **WHEN** der Assistent von A `create_share_link` mit `kind = cardio` und der Id des Laufs zuerst ohne und dann mit dem Token aufruft, und der Assistent von B `list_share_links` aufruft
- **THEN** nennt der erste Aufruf die Art „Cardio“, „Start und Ziel sind auf 200 m verdeckt“ und ein Token ohne Link, erst der zweite erstellt den Link, A sieht ihn mit `cardioSessionId`, und B sieht keinen Link

#### Scenario: Einheit eines anderen Kontos
- **GIVEN** Nutzer B kennt die Id eines Laufs von Nutzer A
- **WHEN** der Assistent von B `create_share_link` mit `kind = cardio` und dieser Id aufruft
- **THEN** entsteht kein Link und das Ergebnis meldet, dass die Einheit nicht gefunden wurde

## MODIFIED Requirements

### Requirement: Puls beim Teilen über den Connector

`create_share_link` SHALL den Schalter `includeHeartRate` mit denselben Regeln wie die REST-API annehmen; ohne Angabe gilt er bei Training und Tag als an, bei Cardio als aus. `list_share_links` MUST `include.heartRate` liefern. Die Zusammenfassung vor der Bestätigung MUST „Puls“ unter „Enthalten“ nennen, wenn die Seite Puls zeigt, und bei Training, Tag und Cardio unter „Ausgeblendet“, wenn der Schalter aus ist.

#### Scenario: Training mit Puls teilen
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat ein beendetes Training mit Pulsreihe, Nutzer B ist ebenfalls verbunden
- **WHEN** der Assistent von A `create_share_link` für das Training ohne `includeHeartRate` und ohne Token aufruft, danach mit dem Token, und der Assistent von B `list_share_links` aufruft
- **THEN** nennt die Zusammenfassung „Puls“ unter „Enthalten“, A sieht in `list_share_links` den Link mit `include.heartRate = true`, und B sieht keinen Link

#### Scenario: Puls ausgeschaltet
- **GIVEN** Nutzer A hat ein beendetes Training mit Pulsreihe
- **WHEN** der Assistent `create_share_link` mit `includeHeartRate = false` ohne Token aufruft
- **THEN** nennt die Zusammenfassung „Puls“ unter „Ausgeblendet“, und der bestätigte Link speichert `include.heartRate = false`

#### Scenario: Cardio ohne Angabe
- **GIVEN** Nutzer A hat einen Lauf mit Strecke und Pulsreihe
- **WHEN** der Assistent `create_share_link` mit `kind = cardio` ohne `includeHeartRate` aufruft und danach mit dem Token bestätigt
- **THEN** nennt die Zusammenfassung „Puls“ unter „Ausgeblendet“, und der Link speichert `include.heartRate = false`

#### Scenario: Cardio mit Puls
- **GIVEN** derselbe Lauf
- **WHEN** der Assistent `create_share_link` mit `kind = cardio` und `includeHeartRate = true` aufruft
- **THEN** nennt die Zusammenfassung „Puls“ unter „Enthalten“
