## ADDED Requirements

### Requirement: Puls beim Teilen über den Connector

`create_share_link` SHALL den Schalter `includeHeartRate` (Standard an) mit denselben Regeln wie die REST-API annehmen; `list_share_links` MUST `include.heartRate` liefern. Die Zusammenfassung vor der Bestätigung MUST „Puls“ unter „Enthalten“ nennen, wenn die Seite Puls zeigt, und bei Training und Tag unter „Ausgeblendet“, wenn der Schalter aus ist.

#### Scenario: Training mit Puls teilen
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat ein beendetes Training mit Pulsreihe, Nutzer B ist ebenfalls verbunden
- **WHEN** der Assistent von A `create_share_link` für das Training ohne `includeHeartRate` und ohne Token aufruft, danach mit dem Token, und der Assistent von B `list_share_links` aufruft
- **THEN** nennt die Zusammenfassung „Puls“ unter „Enthalten“, A sieht in `list_share_links` den Link mit `include.heartRate = true`, und B sieht keinen Link

#### Scenario: Puls ausgeschaltet
- **GIVEN** Nutzer A hat ein beendetes Training mit Pulsreihe
- **WHEN** der Assistent `create_share_link` mit `includeHeartRate = false` ohne Token aufruft
- **THEN** nennt die Zusammenfassung „Puls“ unter „Ausgeblendet“, und der bestätigte Link speichert `include.heartRate = false`
