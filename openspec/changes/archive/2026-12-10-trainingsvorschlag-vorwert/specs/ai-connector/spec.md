## MODIFIED Requirements

### Requirement: Trainingsanalyse über MCP

Der MCP-Server SHALL das lesende Tool `get_training_analysis(period, exerciseId?)` anbieten, das die Trainingsanalyse der App für 4 Wochen, 3 Monate (Standard) oder 1 Jahr liefert: Algorithmusversion, je Übung Einheiten, Trends, Status, Ermüdungssignale, Empfehlung mit Text, Schlafdauer und Alternativen sowie Gründe, dazu den Gesamtteil. Die Beschreibung MUST Regeln und Schwellen samt Deload-Abrundung und Schlafbremse nennen und sagen, dass die Empfehlungen keine medizinische Beratung sind.

#### Scenario: Analyse des Nutzers
- **GIVEN** Nutzer A hat eine eigene Übung in drei Trainings gesteigert, zuletzt 3 × 12 bei 65 kg, Nutzer B hat eine eigene Übung trainiert
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** enthält die Antwort nur die Übung von A mit Status `Progressing`, der Empfehlung `IncreaseWeight` auf 67,5 kg ohne Alternativen und ohne Gründe

#### Scenario: Fremde Übung und unbegrenzter Zeitraum
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` mit der Übung von B oder mit dem Zeitraum `all` aufruft
- **THEN** meldet das Tool einen Fehler statt Daten

#### Scenario: Version und Schlafbremse
- **GIVEN** Nutzer A hat zuletzt 3 × 12 bei 65 kg trainiert und heute einen Check-in mit 340 Minuten Schlaf, Nutzer B hat heute 300 Minuten eingetragen
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** trägt die Antwort `training-analysis-v2`, und die Empfehlung ist `KeepWeight` mit 65 kg × 12 und `SleepMinutes` 340

### Requirement: Pausenvorgaben lesen

Der MCP-Server SHALL `get_training_rest_settings` anbieten: lesend, nur für das eigene Konto, mit `warmupRestSeconds`, `normalRestSeconds`, `suggestionsAsPreviousValues`, `showSuggestionHint`, `saved` und `version`. Ohne gespeicherten Stand MUST es 120, 180 und zweimal `true` mit `saved = false` liefern, ohne zu speichern. Die Beschreibung MUST die Pausen als Vorgaben, nicht gemessene Pausen, und die Schalter als App-Einstellungen für Vorwerte, nicht als Trainingsdaten ausweisen.

#### Scenario: Unkonfiguriertes Konto
- **GIVEN** Nutzer A hat keine Pausenvorgaben gespeichert, Nutzer B hat 60 und 150
- **WHEN** die verbundene App von Nutzer A `get_training_rest_settings` aufruft
- **THEN** liefert es 120, 180, beide Schalter `true`, `saved = false` und Version 0, und der Änderungsfeed bleibt unverändert

#### Scenario: Schalter des eigenen Kontos
- **GIVEN** Nutzer A hat „Vorschlag-Hinweis anzeigen“ ausgeschaltet, Nutzer B hat beide Schalter an
- **WHEN** die verbundene App von Nutzer A `get_training_rest_settings` aufruft
- **THEN** liefert es `showSuggestionHint = false` und `suggestionsAsPreviousValues = true`

### Requirement: Pausenvorgaben ändern

Mit Schreibrecht SHALL `set_training_rest_settings` die genannten Pausenvorgaben und Schalter ändern; mindestens ein Wert, ungenannte bleiben. Grenzen 5–1800 MUST vor jeder Rückfrage geprüft werden. Gleiche Werte enden ohne Schreiben als unverändert. Jede Änderung MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen, im Schreibvorgang die Version erneut prüfen und über denselben Änderungsfeed wie die App schreiben. Unter Protokoll 12 des Schreibgeräts MUST es ablehnen.

#### Scenario: Normal ändern
- **GIVEN** Nutzer A hat 90 und 180 gespeichert und der Client unterstützt kein MRTR
- **WHEN** die verbundene App `set_training_rest_settings` mit `normalRestSeconds = 240` und danach mit dem gelieferten Token aufruft
- **THEN** speichert der Server 90 und 240, und das Telefon übernimmt sie beim nächsten Pull

#### Scenario: Ohne Schreibrecht
- **GIVEN** die verbundene App hat kein Schreibrecht
- **WHEN** sie die Tools auflistet
- **THEN** fehlt `set_training_rest_settings`, und `get_training_rest_settings` ist vorhanden

#### Scenario: Stand geändert
- **GIVEN** die verbundene App hat ein Token für Normal 240 erhalten, und danach hat das Telefon Aufwärmen geändert
- **WHEN** sie mit dem Token erneut aufruft
- **THEN** ändert das Tool nichts und meldet, dass sich der Stand geändert hat

#### Scenario: App mit Protokoll 11
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 11 registriert
- **WHEN** die verbundene App `set_training_rest_settings` bestätigt aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und der Änderungsfeed bleibt unverändert

#### Scenario: Schalter ändern
- **GIVEN** Nutzer A hat beide Schalter an und 90 und 180 gespeichert, Nutzer B hat beide Schalter an
- **WHEN** die verbundene App von Nutzer A `set_training_rest_settings` mit `suggestionsAsPreviousValues = false` und danach mit dem Token aufruft
- **THEN** speichert der Server den Schalter aus und behält 90, 180 und `showSuggestionHint`, und die Schalter von Nutzer B bleiben an
