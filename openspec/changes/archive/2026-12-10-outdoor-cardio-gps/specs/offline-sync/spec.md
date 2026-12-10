## ADDED Requirements

### Requirement: Strecke der Einheit in Protokoll 17

Cardio-Einheiten MUST Protokoll 17 verlangen, weil sie `trackRecorded`, `elevationGainM`, `elevationLossM`, `splits` und `bestEfforts` tragen. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit Cardio-Einheiten MUST mit `upgrade_required` enden, ohne dass Änderungen verloren gehen. Ein Speichern ohne `trackRecorded` MUST die gespeicherten Streckenfelder behalten; einmal gespeicherte Streckenfelder sind unveränderlich.

#### Scenario: App mit Protokoll 16
- **GIVEN** ein Konto mit Cardio-Einheiten und eine App mit Protokoll 16
- **WHEN** sie abruft oder eine Cardio-Änderung sendet
- **THEN** antwortet der Server mit `upgrade_required`, und die Änderung bleibt in der Outbox

#### Scenario: Notiz ändern behält Splits
- **GIVEN** eine Einheit mit Strecke, Splits und Bestzeiten
- **WHEN** eine Änderung nur der Notiz ohne `trackRecorded` ankommt
- **THEN** behält der Server Splits, Höhe, Bestzeiten und `trackRecorded`
