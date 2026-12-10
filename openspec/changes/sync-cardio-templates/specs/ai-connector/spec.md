## ADDED Requirements

### Requirement: Intervall-Vorlagen lesen über MCP

Der MCP-Server SHALL `list_cardio_templates` anbieten: lesend, nur eigene Vorlagen, mitgelieferte zuerst mit `builtIn = true` und fester ID, dann eigene in der App-Reihenfolge. Je Vorlage `templateId`, `name`, `builtIn`, `version` (nur eigene), `totalSeconds`, `needsZones` und Phasen mit `name`, `durationSeconds`, `target` (`None`, `Zone`, `Bpm`), `zone` bzw. `lowBpm`/`highBpm`; dazu `ownCount`, `maxOwn` und `zonesAvailable`. Zonen MUST Nummern bleiben, nie bpm.

#### Scenario: Liste mit eigenen Vorlagen
- **GIVEN** Nutzer A hat „B-Programm“ vor „A-Programm“ angelegt, Nutzer B hat „Fremd“
- **WHEN** die verbundene App von Nutzer A `list_cardio_templates` aufruft
- **THEN** liefert sie „Zone 2 – 30 min“ und „4×4 (Norwegisch)“ mit `builtIn = true` und denselben Phasen wie die App, danach „B-Programm“ und „A-Programm“ mit Version, `ownCount = 2`, `maxOwn = 50`, ohne „Fremd“

#### Scenario: Zonen ohne Profilangaben
- **GIVEN** Nutzer A hat weder Maximalpuls noch Geburtsdatum angegeben
- **WHEN** die verbundene App `list_cardio_templates` aufruft
- **THEN** ist `zonesAvailable = false`, und die Phase „Belastung“ von „4×4 (Norwegisch)“ hat `target = Zone` mit `zone = 4` ohne bpm
- **AND** nach dem Speichern eines Geburtsdatums ist `zonesAvailable = true`

### Requirement: Intervall-Vorlagen ändern über MCP

Mit Schreibrecht SHALL `save_cardio_template` ohne `templateId` ohne Rückfrage anlegen und mit `templateId` Name und/oder Phasen ändern; `delete_cardio_template` löscht. Ändern und Löschen MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen. Validierung und Grenze MUST vor jeder Rückfrage gelten; gleicher Inhalt endet als `Unchanged`. Mitgelieferte, unbekannte und fremde IDs MUST abgelehnt werden. Unter Protokoll 18 des Schreibgeräts MUST jedes Schreiben ablehnen.

#### Scenario: Werkzeugliste Intervall-Vorlagen
- **GIVEN** eine verbundene App mit Schreibrecht
- **WHEN** sie `tools/list` abruft
- **THEN** enthält die Liste `list_cardio_templates`, `save_cardio_template` und `delete_cardio_template`

#### Scenario: Ohne Schreibrecht
- **GIVEN** die verbundene App hat kein Schreibrecht
- **WHEN** sie die Tools auflistet
- **THEN** fehlen `save_cardio_template` und `delete_cardio_template`, und `list_cardio_templates` ist vorhanden

#### Scenario: 4×4 anlegen
- **GIVEN** Nutzer A hat keine eigene Vorlage
- **WHEN** die verbundene App `save_cardio_template` mit Name „4×4 Rad“ und Phasen Aufwärmen 600 s Zone 2, Belastung 240 s Zone 4 und Erholung 180 s 110–130 bpm aufruft
- **THEN** legt der Server die Vorlage ohne Rückfrage an, und das Telefon zeigt sie nach dem nächsten Sync in „Eigene“

#### Scenario: Ändern mit Bestätigung
- **GIVEN** Nutzer A hat „4×4 Rad“ in Version 1 und der Client unterstützt kein MRTR
- **WHEN** die verbundene App den Namen in „4×4 Ergometer“ ändern will und danach mit dem gelieferten Token aufruft
- **THEN** liefert der erste Aufruf eine Zusammenfassung mit `confirmationToken` und ändert nichts, und erst der zweite speichert Version 2 mit den bisherigen Phasen

#### Scenario: Ungültig oder an der Grenze
- **GIVEN** Nutzer A hat 50 eigene Vorlagen
- **WHEN** die verbundene App eine weitere anlegen oder eine Phase mit 20 s Dauer speichern will
- **THEN** meldet das Tool den Fehler ohne Rückfrage und schreibt nichts

#### Scenario: Gleicher Inhalt
- **GIVEN** Nutzer A hat „4×4 Rad“
- **WHEN** die verbundene App sie mit demselben Namen und denselben Phasen speichert
- **THEN** endet das Tool als `Unchanged` ohne Rückfrage und ohne neue Version

#### Scenario: Stand geändert
- **GIVEN** die verbundene App hat ein Token für die Umbenennung von „4×4 Rad“ erhalten, und danach hat das Telefon ihre Phasen geändert
- **WHEN** sie mit dem Token erneut aufruft
- **THEN** ändert das Tool nichts und meldet, dass sich der Stand geändert hat

#### Scenario: Mitgelieferte und fremde Vorlage
- **GIVEN** Nutzer B hat die Vorlage mit ID X
- **WHEN** die verbundene App von Nutzer A `save_cardio_template` oder `delete_cardio_template` mit `builtin-4x4` oder mit X aufruft
- **THEN** lehnt das Tool `builtin-4x4` mit dem Hinweis ab, die Vorlage unter neuem Namen zu kopieren, meldet für X, dass die Vorlage nicht gefunden wurde, und schreibt nichts

#### Scenario: Löschen mit Bestätigung
- **GIVEN** Nutzer A hat „4×4 Rad“ und eine damit aufgezeichnete Einheit
- **WHEN** die verbundene App `delete_cardio_template` aufruft und danach mit dem Token
- **THEN** löscht erst der zweite Aufruf die Vorlage, die Einheit bleibt unverändert, und das Telefon zeigt die Vorlage nach dem nächsten Sync nicht mehr

#### Scenario: App mit Protokoll 17
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 17 registriert
- **WHEN** die verbundene App `save_cardio_template` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und der Änderungsfeed bleibt unverändert

## MODIFIED Requirements

### Requirement: Keine Doppeleinträge durch Wiederholung

Ein anhängendes Schreib-Tool (`log_food`, `apply_day_template`, `log_water` mit Zugabe, `log_workout`, `log_cardio_session`, `shift_training_schedule`, `save_training_plan`, `save_saved_food` und `save_cardio_template` beim Anlegen, `submit_feedback`) SHALL bei einem gleichen Aufruf derselben verbundenen App innerhalb von 2 Minuten das vorhandene Ergebnis mit dem Status `AlreadyDone` liefern, ohne erneut zu schreiben. Mit `again` MUST es trotzdem schreiben, sofern das Tool `again` anbietet.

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

#### Scenario: Cardio mit again wiederholt
- **GIVEN** die verbundene App hat gerade eine Einheit von gestern 18:18 nachgetragen
- **WHEN** sie denselben Aufruf mit `again` wiederholt
- **THEN** lehnt das Tool ihn als Überschneidung mit der eben nachgetragenen Einheit ab, weil `again` nur die Wiederholungsprüfung überspringt, und es bleibt bei einer Einheit

#### Scenario: Lebensmittel doppelt gespeichert
- **GIVEN** die verbundene App hat gerade das eigene Lebensmittel „Müsli“ mit `save_saved_food` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „Müsli“ nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Vorlage doppelt angelegt
- **GIVEN** die verbundene App hat gerade die Intervall-Vorlage „4×4 Rad“ mit `save_cardio_template` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „4×4 Rad“ nur einmal und das Ergebnis trägt `AlreadyDone` mit derselben Vorlagen-ID

