## ADDED Requirements

### Requirement: Strecke über MCP

`get_cardio_session` MUST `hasTrack`, `elevationGainM`, `elevationLossM`, `splits`, `bestEfforts` mit `isPersonalBest` und `routeSummary` (`pointCount`, `isLoop` bei Start-Ziel-Abstand unter 200 m, `startToFinishMeters`, `maxDistanceFromStartMeters`) liefern, `list_cardio_sessions` `hasTrack` und `elevationGainM`. Strecken und Splits anderer Nutzer MUST NOT erscheinen.

#### Scenario: Lauf mit Strecke
- **GIVEN** Nutzer A hat einen Lauf mit hochgeladener Strecke über 5,2 km, Nutzer B einen eigenen Lauf mit Strecke
- **WHEN** die verbundene App von Nutzer A `list_cardio_sessions` und `get_cardio_session` ohne `includeTrack` aufruft
- **THEN** liefert die Liste `hasTrack` und `elevationGainM`, das Detail Splits, Höhe, Bestzeiten und `routeSummary`, aber kein Feld `track`
- **AND** weder Strecke noch Splits von Nutzer B erscheinen

#### Scenario: Strecke noch nicht hochgeladen
- **GIVEN** ein Lauf mit `trackRecorded`, dessen Strecke noch nicht auf dem Server liegt
- **WHEN** die verbundene App `get_cardio_session` aufruft
- **THEN** ist `hasTrack` true, Splits und Höhe sind da, und `routeSummary` ist null

### Requirement: Koordinaten nur auf Anfrage

Koordinaten MUST `get_cardio_session` nur mit `includeTrack: true` liefern, als `track` mit höchstens 1.000 Punkten `[offsetSeconds, latitude, longitude, altitudeM]`, vereinfacht wie die Fixture `gps-track.json` festlegt. Die Tool-Beschreibung und `GainerMcpGuidance.Instructions` MUST sagen, dass Koordinaten nur auf Frage nach der Route angefordert werden.

#### Scenario: Koordinaten angefragt
- **GIVEN** ein Lauf mit 4 800 Streckenpunkten
- **WHEN** die verbundene App `get_cardio_session` mit `includeTrack: true` aufruft
- **THEN** enthält `track` höchstens 1.000 Punkte mit Offset in Sekunden, Breite, Länge und Höhe

### Requirement: Distanz einer Einheit mit Strecke über MCP

`update_cardio_session` MUST die Distanz einer Einheit mit `hasTrack` weder ändern noch leeren, wie die App und die Server-Validierung; der Aufruf MUST als Tool-Fehler ohne Bestätigungs-Token enden. Andere Korrekturen (Notiz, Energie) MUST weiter möglich sein, und ihr Ergebnis MUST wie `get_cardio_session` Bestzeiten und `routeSummary` enthalten, ohne `track`.

#### Scenario: Distanz eines Laufs mit Strecke
- **GIVEN** ein Lauf mit Strecke über 5,2 km
- **WHEN** die verbundene App `update_cardio_session` mit `distanceKm: 6` oder `clear: ["distanceKm"]` aufruft
- **THEN** meldet das Tool einen Fehler ohne Token, und die Distanz bleibt 5,2 km

#### Scenario: Notiz eines Laufs mit Strecke
- **GIVEN** ein Lauf mit hochgeladener Strecke
- **WHEN** die verbundene App die Notiz mit `update_cardio_session` bestätigt ändert
- **THEN** enthält das Ergebnis `hasTrack`, Bestzeiten und `routeSummary`, aber kein Feld `track`
