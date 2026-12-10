## ADDED Requirements

### Requirement: Gespeicherte Lebensmittel lesen über MCP

Der MCP-Server SHALL `list_saved_foods(query, category, includeArchived, offset, limit)` anbieten: Teiltext in Name oder Marke ohne Groß-/Kleinschreibung und mit ä/ö/ü/ß wie ae/oe/ue/ss, Kategorie, standardmäßig nur aktive, `offset` ab 0 und `limit` 1–100 (Standard 50). Sortiert nach Kategorie-Reihenfolge, dann Name, MUST es `total`, alle Felder des Vertrags und `defaultAmount` nur aus dem Bestand des verbundenen Nutzers liefern.

#### Scenario: Suche mit Umlaut und Blättern
- **GIVEN** Nutzer A hat „Müsli“ und 120 weitere aktive sowie ein archiviertes gespeichertes Lebensmittel, Nutzer B „Müsli Fremd“
- **WHEN** die verbundene App von Nutzer A `list_saved_foods` mit `query = "muesli"` und danach ohne Filter mit `offset = 100` aufruft
- **THEN** liefert die erste Antwort nur „Müsli“ mit `defaultAmount`, die zweite 21 Lebensmittel mit `total` 121
- **AND** mit `includeArchived` zählt das archivierte mit, Lebensmittel von Nutzer B nie

### Requirement: Gespeicherte Lebensmittel schreiben über MCP

Mit Schreibrecht SHALL `save_saved_food` ohne `savedFoodId` ohne Rückfrage anlegen, aus Feldern, `fromBarcode` oder `fromRecentEntryId`; ein schon gespeicherter Barcode ergibt `AlreadySaved` mit dessen ID. Ändern, Wiederherstellen und `archive_saved_food` MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen. Fremde IDs MUST wie unbekannte gelten. Unter Protokoll 13 des Schreibgeräts MUST jedes Schreiben gespeicherter Lebensmittel ablehnen.

#### Scenario: Werkzeugliste gespeicherte Lebensmittel
- **GIVEN** eine verbundene App mit Schreibrecht
- **WHEN** sie `tools/list` abruft
- **THEN** enthält die Liste `list_saved_foods`, `save_saved_food` und `archive_saved_food`

#### Scenario: Barcode merken
- **GIVEN** Nutzer A hat Barcode 4001234567890 nicht gespeichert, und Open Food Facts kennt „Skyr Natur“
- **WHEN** die verbundene App `save_saved_food` mit `fromBarcode` zweimal aufruft
- **THEN** legt der erste Aufruf „Skyr Natur“ mit Herkunft `OpenFoodFacts` an, und der zweite liefert `AlreadySaved` mit derselben ID ohne Duplikat

#### Scenario: Aus einem Eintrag merken
- **GIVEN** Nutzer A hat gestern „Haferflocken“ mit Quelle „BLS 4.0“ erfasst
- **WHEN** die verbundene App `save_saved_food` mit dessen `recentEntryId` aufruft
- **THEN** entsteht ein gespeichertes Lebensmittel mit Herkunft `Bls` ohne Code und den Werten des Eintrags

#### Scenario: Ändern und Archivieren mit Bestätigung
- **GIVEN** Nutzer A hat „Skyr“ gespeichert, Nutzer B „Quark“
- **WHEN** die verbundene App von Nutzer A „Skyr“ mit `save_saved_food` ändern und mit `archive_saved_food` archivieren will
- **THEN** liefern beide zuerst eine Zusammenfassung mit `confirmationToken` und schreiben erst mit Token
- **AND** mit der ID von „Quark“ meldet das Tool, dass das Lebensmittel nicht gefunden wurde

#### Scenario: App mit Protokoll 12
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 12 registriert
- **WHEN** die verbundene App `save_saved_food` oder `log_food` mit `savedFoodId` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und `log_food` mit einem Barcode speichert weiterhin

### Requirement: Gespeicherte Lebensmittel als Quelle über MCP

`get_food_by_barcode` MUST, abweichend von „Lebensmittel über MCP“, zuerst die eigenen aktiven gespeicherten Lebensmittel prüfen und bei einem Treffer ohne externen Aufruf mit `savedFoodId` und Quelle „Gespeichert“ antworten. `search_foods` SHALL zusätzlich `savedMatches` (bis 5) nach der Regel von `list_saved_foods` liefern, Katalogtreffer und Paging unverändert. `log_food` und `save_saved_meal` MUST `savedFoodId` als Quelle annehmen und Snapshots nach dem Vertrag erzeugen.

#### Scenario: Barcode aus dem eigenen Bestand
- **GIVEN** Nutzer A hat „Skyr“ mit Barcode 4001234567890 gespeichert, und jeder Aufruf von Open Food Facts gilt als Fehler
- **WHEN** die verbundene App `get_food_by_barcode` mit diesem Barcode aufruft
- **THEN** liefert das Tool „Skyr“ mit `savedFoodId` und Quelle „Gespeichert“, ohne Open Food Facts aufzurufen

#### Scenario: Suche mit gespeicherten Treffern
- **GIVEN** Nutzer A hat „Skyr Natur“ gespeichert
- **WHEN** die verbundene App `search_foods` mit „skyr“ aufruft
- **THEN** enthält `savedMatches` „Skyr Natur“, und die Katalogtreffer folgen unverändert

#### Scenario: Eintrag aus gespeichertem Lebensmittel
- **GIVEN** Nutzer A hat das eigene Lebensmittel „Protein-Shake“ mit der Portion „1 Shake“ 330 g gespeichert
- **WHEN** die verbundene App `log_food` mit dessen `savedFoodId` ohne Menge und danach `save_saved_meal` mit einem Bestandteil aus derselben ID aufruft
- **THEN** steht „Protein-Shake“ mit 330 g, 1 Stück und Quelle „Eigenes Lebensmittel“ im Tagebuch, und das Gericht enthält denselben Snapshot

## MODIFIED Requirements

### Requirement: Schreib-Tools für Ernährung, Wasser, Körper und Strava

Der MCP-Server SHALL verbundenen Apps mit Schreibrecht Tools anbieten, die Ernährung, Wasser, Check-ins, Gewichtsziel und Strava-Export ändern. Sie MUST nur Daten des Nutzers der verbundenen App ändern, dieselben fachlichen Regeln wie der Sync prüfen und jede Änderung ohne Ursprungsmutation in den Änderungsfeed schreiben. Während eines Gerätewechsels MUST jedes Schreib-Tool für synchronisierte Daten ablehnen. Datumsangaben MUST zwischen 30 Tagen vor und 7 Tagen nach heute liegen.

#### Scenario: Werkzeugliste
- **GIVEN** eine verbundene App mit Schreibrecht
- **WHEN** sie `tools/list` abruft
- **THEN** enthält die Liste `log_food`, `update_nutrition_entry`, `delete_nutrition_entry`, `set_day_kind`, `apply_day_template`, `save_day_template`, `delete_day_template`, `save_saved_meal`, `archive_saved_meal`, `save_saved_food`, `archive_saved_food`, `set_nutrition_targets`, `apply_calculated_nutrition_targets`, `log_water`, `save_check_in`, `set_body_goal`, `set_profile` und `update_strava_settings`

#### Scenario: Eintrag aus einem Gericht
- **GIVEN** Nutzer A hat das Gericht „Overnight Oats“ mit zwei Komponenten und Standardportion 1, Nutzer B ein eigenes Gericht
- **WHEN** die verbundene App von Nutzer A `log_food` mit diesem Gericht, Portion 1,5 und Frühstück für heute aufruft
- **THEN** enthält der Ernährungstag zwei neue Frühstückseinträge hinter den vorhandenen mit 1,5-fachen Mengen, und der Änderungsfeed enthält den Tag ohne Ursprungsmutation
- **AND** mit dem Gericht von Nutzer B meldet das Tool, dass es nicht gefunden wurde

#### Scenario: Wasser hinzufügen
- **GIVEN** Nutzer A hat heute 1.500 ml gespeichert
- **WHEN** die verbundene App `log_water` mit 250 ml aufruft
- **THEN** stehen 1.750 ml am Tag, und Nutzer B bleibt unverändert

#### Scenario: Gerätewechsel läuft
- **GIVEN** für das Konto läuft eine Geräteübergabe
- **WHEN** die verbundene App `log_water` aufruft
- **THEN** meldet das Tool, dass gerade ein Gerätewechsel läuft, und schreibt nichts

#### Scenario: Ernährungsziel ab Montag
- **GIVEN** Nutzer A hat ein Ziel seit dem 1. November
- **WHEN** die verbundene App `set_nutrition_targets` mit 2.300 kcal und Makros ab dem nächsten Montag aufruft und der Nutzer bestätigt
- **THEN** endet das bisherige Ziel am Sonntag davor und das neue gilt ab Montag

#### Scenario: Ziel von heute ersetzen
- **GIVEN** Nutzer A hat ein Ziel, das heute beginnt
- **WHEN** die verbundene App `set_nutrition_targets` ab heute aufruft und der Nutzer bestätigt
- **THEN** gilt das neue Ziel ab heute unter derselben Versions-ID
- **AND** die Rückfrage nennt, dass das Ziel von heute ersetzt wird, kein Ende am Vortag

#### Scenario: Begonnenes geplantes Ziel
- **GIVEN** ein geplantes Ziel gilt für den Server schon als begonnen (Beginn spätestens morgen in UTC)
- **WHEN** die verbundene App ein früher beginnendes Ziel setzen will
- **THEN** nennt das Tool ohne Rückfrage dieses Ziel und ändert nichts

#### Scenario: Körperzusammensetzung per save_check_in
- **GIVEN** Nutzer A hat einen Check-in mit 80 kg, 15 % Körperfett und 68 kg fettfreier Masse
- **WHEN** die verbundene App `save_check_in` für diesen Tag nur mit `restingHeartRateBpm` aufruft
- **THEN** bleiben Körperfett und fettfreie Masse unverändert
- **AND** mit `bodyFatPercent` 1,9 oder `leanBodyMassKg` ab dem Gewicht meldet das Tool einen Fehler am Feld

### Requirement: Keine Doppeleinträge durch Wiederholung

Ein anhängendes Schreib-Tool (`log_food`, `apply_day_template`, `log_water` mit Zugabe, `log_workout`, `shift_training_schedule`, `save_training_plan` beim Anlegen, `save_saved_food` beim Anlegen, `submit_feedback`) SHALL bei einem gleichen Aufruf derselben verbundenen App innerhalb von 2 Minuten das vorhandene Ergebnis mit dem Status `AlreadyDone` liefern, ohne erneut zu schreiben. Mit `again` MUST es trotzdem schreiben, sofern das Tool `again` anbietet.

#### Scenario: Wiederholter Aufruf
- **GIVEN** die verbundene App hat gerade `log_water` mit 250 ml für heute aufgerufen
- **WHEN** sie denselben Aufruf nach einer Zeitüberschreitung wiederholt
- **THEN** stehen weiterhin nur 250 ml mehr am Tag und das Ergebnis trägt `AlreadyDone`
- **AND** mit `again` kommen weitere 250 ml hinzu

#### Scenario: Training doppelt gesendet
- **GIVEN** die verbundene App hat gerade das Training von gestern 18:00 Uhr mit `log_workout` eingetragen
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es das Training nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Plan doppelt angelegt
- **GIVEN** die verbundene App hat gerade den Plan „Push“ mit `save_training_plan` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „Push“ nur einmal und das Ergebnis trägt `AlreadyDone` mit derselben Plan-ID

#### Scenario: Feedback doppelt bestätigt
- **GIVEN** die verbundene App hat gerade `submit_feedback` mit Token bestätigt
- **WHEN** sie denselben Aufruf mit demselben Token innerhalb von 2 Minuten wiederholt
- **THEN** gibt es das Feedback nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Lebensmittel doppelt gespeichert
- **GIVEN** die verbundene App hat gerade das eigene Lebensmittel „Müsli“ mit `save_saved_food` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „Müsli“ nur einmal und das Ergebnis trägt `AlreadyDone`
