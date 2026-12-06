# Design

## D1 Feld und Standardzeiten

`NutritionEntry` (nicht die gemeinsame Basis `NutritionEntryValues`) erhält `LocalTime` als `TimeOnly`, Spalte `time without time zone`, `NOT NULL`, Check-Constraint auf volle Minuten. Vorlagen-Einträge und Gerichte bleiben ohne Uhrzeit.

`NutritionMealTimes` in Core enthält die einzige Tabelle der Standardzeiten (Frühstück 08:00, Mittagessen 12:00, Abendessen 19:00, Snacks 15:00) und das Wire-Format „HH:mm“ (Parsen und Formatieren). Die App spiegelt die Tabelle in `nutrition.dart`; ein Unit-Test je Seite prüft dieselben vier Werte.

## D2 Eingabe und Kompatibilität

`NutritionEntryInput.LocalTime` ist optional. Sekunden oder Bruchteile MUST abgelehnt werden. Der `NutritionDayMutationHandler` löst fehlende Uhrzeiten auf: gespeicherte Uhrzeit derselben Eintrags-ID am Tag, sonst Standardzeit der Mahlzeit. Er liest die alten Einträge vor dem Ersetzen ohnehin. Damit gilt die Regel für alte Apps, wartende Outbox-Einträge und MCP gleich.

## D3 Wire-Format

Payload-Feld `localTime` optional, Snapshot-Feld `localTime` als „HH:mm“ über einen eigenen `JsonConverter` am Snapshot-Feld (keine globale Änderung der Sync-Serialisierung). Für Vorlagen-Snapshots bleibt das Feld leer und wird nicht geschrieben. `NutritionEntryResponse.LocalTime` ist als neues Antwortfeld optional (immer gesetzt bei Tageseinträgen).

## D4 Migration und Sync-Feed

`AddNutritionEntryTime`: Spalte nullable anlegen, nach Mahlzeit füllen, `NOT NULL` setzen, Check-Constraint. Danach je Nutzer und Ernährungstag mit vorhandenem Feed-Eintrag in der aktuellen Version ein neuer Batch ohne Ursprungsmutation (wie serverseitige Korrekturen in `SyncChangeFeedWriter`): Revision fortlaufend ab `sync.user_state.CurrentRevision + 1`, Snapshot = jüngster vorhandener Snapshot des Tags, dessen Einträge `localTime` aus der Datenbank erhalten. `CurrentRevision` und `Version` des Sync-Zustands werden entsprechend erhöht. Die Ressourcenversion des Tags bleibt unverändert, damit wartende App-Änderungen auf derselben Basisversion keinen Konflikt bekommen. Tage ohne Feed-Eintrag hat nie eine App gezogen; sie brauchen keinen.

## D5 App

- Modell `NutritionEntry.localTime` (`NutritionTime`, nullable, nur bei Tageseinträgen gesetzt; Vorlagen speichern keine). Serialisierung nur bei gesetztem Wert.
- Mengenschritt: Zeile „Uhrzeit“ mit vorhandene Cupertino-Zeitwahl (`GainerDateRow` im Zeitmodus mit `GainerTimeOfDayPicker`, Minutenschritt 1), vorbelegt mit aktueller Uhrzeit für heute, sonst Standardzeit der gewählten Mahlzeit. Bearbeiten-Sheet: dieselbe Zeile. Eintragszeile: Uhrzeit dezent im Untertitel.
- Vorlage anwenden: Standardzeit der Mahlzeit. Gericht für heute einfügen: aktuelle Uhrzeit, sonst Standardzeit.
- Local-Store: Schema-Schlüssel `nutrition-schema-version`. Einmalig werden Ernährungstage ohne wartenden Outbox-Eintrag und ohne offenen Konflikt gelöscht und der Pull-Cursor zurückgesetzt. Tage mit wartenden Einträgen bleiben; die Zusammenführung übernimmt die Uhrzeit vom Server, und fehlende Uhrzeiten im gesendeten Stand ergänzt der Server (D2).

## D6 MCP

`log_food(time?)`: „HH:mm“, ungültig ⇒ Tool-Fehler. Ohne Angabe heute die aktuelle Zeit in `McpDates.TimeZone`, sonst Standardzeit. `update_nutrition_entry(time?)` ändert die Uhrzeit (bestätigungspflichtig wie Menge und Mahlzeit). `apply_day_template` setzt Standardzeiten. `get_nutrition_days` und alle Schreib-Ergebnisse liefern `localTime`. Bestehende Einträge behalten beim Neuschreiben eines Tages ihre Uhrzeit.

## Risiken

- Großer Feed-Nachschub bei vielen Tagen: ein Batch je Tag, einmalig; die App zieht ohnehin seitenweise.
- Alte Apps verwerfen `localTime` beim Zusammenführen; der Server erhält die Uhrzeit nach D2.
