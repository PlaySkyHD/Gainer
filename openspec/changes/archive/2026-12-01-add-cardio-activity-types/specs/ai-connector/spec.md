## ADDED Requirements

### Requirement: Sportart in den Cardio-Tools

`list_cardio_sessions` und `get_cardio_session` SHALL je Einheit den Wire-Namen der Sportart (`activityType`) und ihr deutsches Label (`activityLabel`) liefern, z. B. `Rowing` und „Rudergerät“. Cardio-Einheiten MUST weiterhin nur in der App geschrieben werden.

#### Scenario: Laufeinheit lesen
- **GIVEN** Nutzer A hat gestern eine Laufeinheit gespeichert
- **WHEN** die verbundene App `list_cardio_sessions` aufruft
- **THEN** enthält die Einheit `activityType` „Running“ und `activityLabel` „Laufen“
