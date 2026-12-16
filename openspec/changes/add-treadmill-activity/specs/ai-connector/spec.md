## ADDED Requirements

### Requirement: Steigung in den Cardio-Tools

`get_cardio_session` und `list_cardio_sessions` SHALL bei einer Laufband-Einheit `inclinePercent` liefern. Mit Schreibrecht MUST `log_cardio_session` und `update_cardio_session` `inclinePercent` (0–30, nur `Treadmill`) annehmen, `update_cardio_session` auch über `clear`; sonst ist es ein Tool-Fehler. Die Tool-Beschreibungen MUST „Treadmill (Laufband)“ nennen; `save_training_plan` MUST Cardio-Blöcke `Treadmill` annehmen.

#### Scenario: Laufband nachtragen
- **GIVEN** Nutzer A hat gestern um 7:00 keine Cardio-Einheit, Nutzer B hat eigene Einheiten
- **WHEN** die verbundene App von Nutzer A `log_cardio_session` mit `Treadmill`, gestern, 7:00, 30 min, 5 km und `inclinePercent` 2 aufruft
- **THEN** entsteht eine Einheit `Treadmill` mit 2,0 % und geschätzter Energie mit Methode `speed`, und Nutzer B sieht sie nicht

#### Scenario: Steigung beim Laufen
- **GIVEN** die verbundene App hat Schreibrecht
- **WHEN** sie `log_cardio_session` mit `Running` und `inclinePercent` 2 oder mit `Treadmill` und 31 aufruft
- **THEN** lehnt das Tool mit einer Fehlermeldung ab und speichert nichts
