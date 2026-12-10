# Proposal

## Why

In der App lassen sich Distanz, Ø-Leistung, Energie und Notiz einer Cardio-Einheit ändern, und die Einheit lässt sich löschen, auch wenn sie aus Apple Health importiert wurde. Über den KI-Connector (MCP) geht beides nicht: Es gibt nur `list_cardio_sessions` und `get_cardio_session`, und die Guidance sagt „Cardio sessions have no tool to log or change them“. Der Assistent kann eine falsch importierte oder doppelte Einheit also nicht korrigieren (#833, Folge-Issue der MCP-Parität #818; Energievertrag aus #820).

## What Changes

- Neues Schreib-Tool `update_cardio_session` (`Destructive = true`, Bestätigung): ändert `distanceKm`, `averagePowerWatts`, `energyKcal` und `notes` einer eigenen Einheit mit den Grenzen der App; ausgelassene Werte bleiben, `clear` leert sie, eine leere Notiz leert die Notiz. Eine Ø-Leistung bei Sportarten ohne Leistung ist ein Tool-Fehler. Eine angegebene Energie gilt als `manual`; `clear` mit `energyKcal` stellt die Schätzung nach #820 wieder her; eine Schätzung rechnet der Server nach jeder Änderung neu, `manual`, `watch` und `imported` bleiben. Die Frage nennt Sportart, Datum, Startzeit und jeden geänderten Wert alt → neu. Ergebnis wie `get_cardio_session`.
- Neues Schreib-Tool `delete_cardio_session` (`Destructive = true`, Bestätigung): löscht eine eigene Einheit. Die Frage nennt Sportart, Datum, Startzeit, Dauer und die Folgen für Apple Health, Strava und den erneuten Import.
- `IConnectorWriteSession` bekommt `UpdateCardioSessionAsync` und `DeleteCardioSessionAsync` über den bestehenden `CardioSessionMutationHandler`; beide laufen über `IConnectorWriter.WriteAsync` ohne eigene Mindestversion.
- Die Energieschätzung für MCP-Writes (`WorkoutEnergy`) rechnet auch Cardio-Einheiten mit Sportart, aktiver Dauer, Distanz, Ø-Leistung und Puls.
- `GainerMcpGuidance.Instructions` und der Skill `fitness-data-principles` nennen beide Tools; neue Zeile in der Tabelle „Log and change data“.
- `ConnectorFlowTests.Parity` führt `CardioSession` mit beiden Tools statt als bekannte Lücke.
- Kommentar in `three_way_merge.dart` korrigiert („Cardio (keine geprüfte JSON-Form; fremde Änderungen ergeben einen sichtbaren Konflikt)“).
- Keine Breaking Changes.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ai-connector`: neue Anforderungen „Cardio-Einheiten über MCP ändern und löschen“ und „Energie beim Ändern einer Cardio-Einheit über MCP“; „Sportart in den Cardio-Tools“ geändert (der Satz „Cardio-Einheiten MUST weiterhin nur in der App geschrieben werden“ widerspricht den neuen Tools).
- `agent-workflows`: „MCP-Parität als Regel mit Prüfung“ geändert; das Szenario „Bekannte Lücke mit Folge-Issue“ nennt nicht mehr `CardioSession` und #833 als Beispiel.

## Impact

- **MCP/Backend:** neue Klasse `GainerCardioWriteTools`, Registrierung in `GainerConnectorExtensions`, `GainerCardioTools` gibt die Abbildung auf `CardioSessionResult` frei, `WorkoutEnergy` mit Cardio-Variante, `IConnectorWriteSession` und `ConnectorWriter.Training.cs`, `GainerMcpGuidance`, `Skills/fitness-data-principles/SKILL.md`.
- **Datenmodell und Sync:** keine Änderung, keine Migration, keine neue Sync-Protokollversion. Die App führt fremde Cardio-Änderungen nicht zusammen; trifft eine Connector-Änderung auf eine wartende lokale Änderung derselben Einheit, entsteht der übliche sichtbare Konflikt (wie bei `set_body_goal`). Eine gelöschte Einheit hinterlässt in der App einen Tombstone, darum kommt eine importierte nicht zurück.
- **App:** nur der Kommentar in `apps/mobile/lib/data/repositories/sync/three_way_merge.dart`. Apple Health und Strava verhalten sich wie bei einer Änderung oder Löschung in der App.
- **Security:** Nutzer aus `IUserContext`; fremde Einheiten verhalten sich über den Query-Filter wie unbekannte. Beide Tools nur mit Schreibrecht, `Destructive = true` mit `ConnectorConfirmations.Check`. Keine Fitnessdaten in Logs.
- **Datenschutz:** keine neue Kategorie, kein neuer Empfänger, keine neue Speicherung; die Datenschutzerklärung (`deploy/Caddyfile`, `handle /datenschutz`) nennt den Assistenten über MCP schon. Privacy-Manifeste unverändert, weil sich die App nicht ändert.
- **Non-Goals:** Cardio nachtragen (#834), Strava-Versand (#836, schon gemergt), Zusammenführen fremder Cardio-Änderungen in der App, Ändern von Sportart, Zeiten, Puls oder Phasen.
- **Phase:** private Kernjourney (KI-Connector, Parität zur App).
