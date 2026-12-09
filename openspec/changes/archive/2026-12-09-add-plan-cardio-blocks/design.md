# Design

## D1 – Kindtabellen statt Planeinträge

Cardio-Blöcke liegen in `training_plan_cardio_blocks` und `workout_cardio_blocks`, nicht in Planeinträgen oder `workout_sets`. Alle Kennzahlen lesen nur Sätze; Volumen, Rekorde, Vorwerte und Alternativen bleiben ohne Sonderfälle unberührt (wie D1 von `add-workout-mobility-block`). Beide Tabellen gehören dem Nutzer (`IUserOwnedEntity`, globaler Filter), hängen per Fremdschlüssel mit Cascade an Plan bzw. Training und haben einen eindeutigen Index auf Eltern-ID + Position.

## D2 – Wire-Format

Plan: `{ "cardioBlockId": uuid, "placement": "before"|"after", "kind": "warmup"|"cooldown"|"standalone", "activityType": "Elliptical", "targetMinutes": 5, "intensity": "locker" }`, Position = Reihenfolge der Liste. Training: dieselben Felder plus `"completed": bool`. `activityType` nutzt die Werte von `CardioActivityTypes`, damit ein Block eindeutig zu Cardio-Einheiten passt; freie Gerätenamen gibt es nicht. Lage und Art sind unabhängig (die Anforderung nennt beide Felder), Standard für Aufwärmen ist „vorher“, für Cool-down „danach“.

## D3 – `null` gegenüber Liste

Fehlt `cardioBlocks`, lässt der Server die Blöcke stehen und liefert sie im Snapshot. So verlieren ältere Apps (eigener Planeditor, eigener Merge ohne das Feld) und die Workout-Schreib-Tools (`log_workout`, `update_workout`) nichts. Die neue App sendet immer eine Liste; ein Outbox-Body einer älteren App-Version ohne Feld wird ohne Feld gesendet. Löschen und Einfügen laufen wie bei Planeinträgen in einer Transaktion, Löschen zuerst gespeichert.

## D4 – Erledigt

Ein Block im Training ist erledigt, wenn `completed` gesetzt ist („von Hand“) oder eine nicht gelöschte Cardio-Einheit derselben Sportart am lokalen Tag des Trainingsstarts beginnt („Cardio-Einheit“). Der automatische Teil wird nie gespeichert: Wird die Einheit gelöscht, ist der Block wieder offen. Der Tag folgt `LocalDays` (Server, Europe/Berlin) bzw. der Gerätezeitzone (App). Eine Einheit erledigt jeden passenden Block des Tages; die Anforderung verlangt nur „eine passende Einheit an dem Tag“, eine Zuordnung Einheit ↔ Block gibt es nicht. Ein automatisch erledigter Block lässt sich nicht von Hand öffnen; die Zeile nennt den Grund.

## D5 – Start, Duplizieren, Als Plan speichern

Beim Start aus einem Plan kopiert die App jeden Block mit neuer ID und `completed = false`. Duplizieren vergibt neue Block-IDs. „Als Plan speichern“ übernimmt die Blöcke ohne `completed`. „Training wiederholen“ übernimmt sie wie die Mobilitätseinträge nicht.

## D6 – Oberfläche

Planeditor: Abschnitt „Cardio“ unter den Übungen mit je einer Zeile („Crosstrainer · 5 min“, Untertitel „Vorher · Aufwärmen · locker“), Wischen zum Löschen, Tipp öffnet das Sheet; „Cardio hinzufügen“ öffnet es leer. Das Sheet hat Segmente für Lage und Art, eine Sportart-Auswahl, einen Minuten-Stepper (±1, 1–180) und ein Textfeld für die Intensität. Trainingsscreen: Karte „Cardio vorher“ über den Übungen, „Cardio danach“ unter ihnen (vor „Dehnen & Mobilität“); jede Zeile hat einen Haken.

## D7 – MCP

`TrainingPlanResult` erhält `CardioBlocks` (ID, Lage, Art, Sportart mit deutschem Namen, Minuten, Intensität). `save_training_plan` erhält `cardioBlocks`: eine Liste ersetzt alle Blöcke, `cardioBlockId` behält einen Block, ausgelassene Felder behalten dann ihre Werte; ohne Argument bleiben die Blöcke. Die Bestätigungsfrage nennt geänderte Blöcke. `get_workout` liefert `CardioBlocks` mit `Done` und `DoneBy` (`manual`, `cardioSession` oder null). Kein Schreib-Tool für das Abhaken: laufende Trainings erfasst nur das Gerät.

## D8 – Nicht im Umfang

Pulszonen, Cardio-Statistik, neue Wege Cardio aufzuzeichnen, Umwandeln vorhandener Plannotizen in Blöcke, Anzeige in Zusammenfassung und Tagebuch.
