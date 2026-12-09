## ADDED Requirements

### Requirement: Pausen in den Cardio-Tools

`list_cardio_sessions` MUST als `durationMinutes` die aktive Dauer ohne Pausen und zusätzlich `pausedMinutes` liefern. `get_cardio_session` MUST als `activeDurationSeconds` die aktive Dauer und zusätzlich `pausedSeconds` und `pauses` (Beginn- und Ende-Offset in Sekunden ab Start) liefern. Die Tool-Beschreibungen MUST „aktive Zeit ohne Pausen“ nennen. Pausen anderer Nutzer MUST NOT erscheinen.

#### Scenario: Einheit mit Pause
- **GIVEN** Nutzer A hat eine Einheit von 25:00 Uhrzeit mit einer Pause von 2:20, Nutzer B eine eigene Einheit
- **WHEN** die verbundene App von Nutzer A `list_cardio_sessions` und `get_cardio_session` aufruft
- **THEN** liefert die Liste `durationMinutes` 23 und `pausedMinutes` 2, das Detail `activeDurationSeconds` 1360, `pausedSeconds` 140 und eine Pause
- **AND** die Einheit von Nutzer B erscheint nicht
