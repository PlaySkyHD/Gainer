# Design

## Context

Motivation siehe proposal.md. Der Server kann Cardio-Einheiten schon speichern und löschen: `SaveCardioSessionMutation` und `DeleteCardioSessionMutation` mit Basisversion, ausgeführt vom `CardioSessionMutationHandler`, geprüft von `CardioSessionValidation` (Distanz 0–1000 km, Ø-Leistung 0–3000 W nur bei Sportarten mit Leistung, Energie 0–20000 kcal über `UnitEnergyValidation`, Notiz höchstens 2000 Zeichen). Die App ändert Werte in `CardioRepository.updateDetails`: eine gleiche Energie behält die bisherige, `null` leert sie, ein neuer Wert wird `manual`; danach rechnet `_withEnergy` eine Schätzung oder fehlende Energie mit den Körperwerten am Starttag neu (`UnitEnergy.resolve`, gemessene, eingegebene und importierte bleiben). Der Server hat dieselbe Regel in `UnitEnergy.Resolve` (gemeinsame Fixture `unit-energy.json`). `WorkoutEnergy` liefert sie für MCP-Writes bisher nur für Krafttrainings.

## Goals / Non-Goals

**Goals:** dieselben Felder, Grenzen, Energieregeln und Folgen wie die Detailansicht der App; Bestätigung mit alt → neu; keine Änderung an Handler, Sync oder App-Logik.

**Non-Goals:** Cardio anlegen (#834), Sportart, Zeiten, Puls, Phasen oder Pausen ändern, Drei-Wege-Merge für Cardio in der App.

## Decisions

### Schreibweg über die Connector-Session

`IConnectorWriteSession` bekommt `UpdateCardioSessionAsync(long baseVersion, CardioSessionValues session, …)` und `DeleteCardioSessionAsync(Guid sessionId, long baseVersion, …)`. Die Signatur folgt `SaveWorkoutAsync(long baseVersion, WorkoutValues workout)`: Die ID steckt in den Werten. Die Update-Methode verlangt eine positive Basisversion und legt so nie eine Einheit an; das Anlegen bringt #834. Beide laufen über `IConnectorWriter.WriteAsync` ohne eigene Mindestversion (Protokoll 6), wie `set_body_goal`: Die App führt fremde Cardio-Änderungen nicht zusammen, sondern übernimmt sie oder zeigt bei einer wartenden lokalen Änderung den üblichen Konflikt. Verworfen: Cardio in den Drei-Wege-Merge aufnehmen samt neuer Protokollversion (Entscheidung im Issue).

### Werte aus der gespeicherten Einheit

Das Tool liest die Einheit mit `ICardioSessionQueries.GetAsync` (Query-Filter: fremd = unbekannt) und baut `CardioSessionValues` aus dem Snapshot. Nur Distanz, Ø-Leistung, Energie (mit Methode und Algorithmus) und Notiz ändern sich; Sportart, Zeiten, Zone, Puls, RR, Gurt, Erholung, Vorlage, Phasen, Herkunft und Pausen gehen unverändert mit. Im Schreibvorgang liest das Tool die Einheit erneut; weicht die Version von der bestätigten ab, endet der Aufruf mit „The data changed since the confirmation …“ wie `update_workout`.

### Argumente und `clear`

- `distanceKm`, `averagePowerWatts`, `energyKcal`, `notes` sind optional; ausgelassene Werte bleiben.
- `clear` nennt Felder zum Leeren (`distanceKm`, `averagePowerWatts`, `energyKcal`, `notes`, Groß-/Kleinschreibung egal) wie `set_profile`: ein unbekannter Name, ein Feld, das gesetzt und geleert wird, und ein Aufruf ohne Wert und ohne `clear` sind Tool-Fehler. Eine leere oder nur aus Leerzeichen bestehende `notes` leert die Notiz ebenfalls.
- Zahlen rundet das Tool auf die gespeicherte Genauigkeit (Distanz 3, Leistung und Energie 2 Nachkommastellen, kaufmännisch), damit Vorschau, Unverändert-Prüfung und Ergebnis dem gespeicherten Wert entsprechen.

### Prüfungen vor der Bestätigung

Eine Ø-Leistung bei einer Sportart ohne Leistung ergibt den Tool-Fehler „Diese Sportart hat keine Ø-Leistung.“ Danach prüft das Tool die neuen Werte mit `CardioSessionValidation.Normalize`, bevor es eine Vorschau ausgibt. Fehler kommen als „The values are invalid: distanceKm: The value must be between 0 and 1000.“ (Schlüssel in der Schreibweise der Argumente, Grenzwert aus der gemeinsamen Validierung). So gibt es kein Token für einen Aufruf, den der Server danach ablehnen würde, und die Grenzen stehen an einer Stelle.

### Energie wie im Cardio-Detail

Die angeforderte Energie folgt `_editedEnergy` der App:

- `energyKcal` gleich der gespeicherten Energie: die gespeicherte bleibt mit Methode und Algorithmus.
- anderer Wert: `manual` ohne Algorithmus.
- `clear` mit `energyKcal`: keine Energie.

Danach löst `WorkoutEnergy.ResolveCardioAsync` die Energie mit `UnitEnergy.Resolve` auf: Sportart als Art, aktive Dauer ohne Pausen (`CardioPauses.ActiveDuration`), Ø-Leistung, Distanz, Pulsreihe, Intervall und Pausen, Körperwerte wie bei Trainings (Profil, Alter am lokalen Starttag, jüngstes Check-in-Gewicht am oder vor diesem Tag, Europe/Berlin). `manual`, `watch` (#831) und `imported` bleiben, eine Schätzung oder fehlende Energie wird neu gerechnet; ohne Gewicht fehlt sie. Das gilt nach jeder Änderung wie in der App, also auch bei einer neuen Notiz. `WorkoutEnergy` bekommt dafür eine gemeinsame Personenermittlung und die zweite Methode; der Klassenname bleibt, um die Trainings-Tools nicht anzufassen.

### Unverändert

`Unchanged` kommt zurück, wenn die angeforderten Werte (vor der Energieauflösung) den gespeicherten gleichen oder sich nach der Energieauflösung keine Distanz, Ø-Leistung, Notiz, kcal oder Methode unterscheidet. So löst ein Aufruf mit den gespeicherten Werten keine Rückfrage zu einer zwischenzeitlich anderen Schätzung aus, und `clear` auf eine Schätzung, die gleich bleibt, ändert nichts. Ausnahme: `clear` mit `energyKcal` löst die Energie immer auf, auch wenn sie schon leer ist; so entsteht die Schätzung, sobald ein Gewicht für den Tag vorliegt, wie beim nächsten Speichern in der App.

### Bestätigungsfragen

- Ändern: „Cardio-Einheit Laufen vom 08.12.2026 um 07:00 ändern: Distanz leer → 6 km; Energie 332 kcal (geschätzt) → 482 kcal (geschätzt)?“ Werte deutsch formatiert (`McpWrites.Number`), leere Werte als „leer“, Notizen in Anführungszeichen und auf 80 Zeichen gekürzt. Die Energie erscheint, sobald sich Wert oder Methode ändern, auch als Folge einer anderen Änderung.
- Löschen einer in Gainer aufgezeichneten Einheit: „Cardio-Einheit Laufen vom 08.12.2026 um 07:00 (30 min) löschen? Sie verschwindet aus Gainer; die App löscht sie auch aus Apple Health, falls sie dorthin exportiert wurde. Eine schon an Strava gesendete Aktivität bleibt dort bestehen.“
- Löschen einer importierten Einheit: „… löschen? Sie verschwindet aus Gainer und wird nicht erneut aus Apple Health importiert; das Workout in Apple Health bleibt bestehen. Eine schon an Strava gesendete Aktivität bleibt dort bestehen.“ Gainer exportiert importierte Einheiten nie nach Apple Health (Spec `cardio`), darum ersetzt der Satz zum Workout in Apple Health hier den Export-Hinweis; so verspricht die Frage keine Löschung, die nicht stattfindet.
- Die Dauer ist die aktive Dauer in Minuten wie in `list_cardio_sessions`. Die Bindung des Tokens enthält Einheit, Version und die Werte nach der Energieauflösung, also auch die gezeigte Energie: Ändert sich die Schätzung bis zur Bestätigung, etwa durch ein neues Check-in-Gewicht, passt das Token nicht mehr und der Nutzer sieht die neue Zahl.
- Bleibt nach der Energieauflösung nichts Sichtbares übrig (nur eine andere Algorithmus-Version der Schätzung), endet der Aufruf als `Unchanged`.

### Ergebnis

Beide Tools liefern `WriteResult<CardioSessionResult>`. `update_cardio_session` gibt bei `Done` und `Unchanged` die Einheit wie `get_cardio_session` zurück, einschließlich `energyMethod` und Strava-Stand; dafür gibt `GainerCardioTools` seine Abbildung als `internal static` frei. `delete_cardio_session` liefert nur die Zusammenfassung. Fehler der Cardio-Handler (Validierung, Konflikt, nicht gefunden) übersetzt das Tool selbst in Tool-Fehler ohne gespeicherte Werte.

### Guidance, Skill, Parität und Kommentar

- `GainerMcpGuidance.Instructions`: Cardio-Einheiten werden in der App aufgezeichnet oder aus Apple Health importiert; `update_cardio_session` korrigiert ihre Werte, `delete_cardio_session` löscht eine; kein Tool legt eine an.
- `fitness-data-principles/SKILL.md`: Aufzählung der Schreibwünsche, Cardio-Absatz („There is no tool to log cardio.“ bleibt bis #834), Energie-Absatz, Tabellenzeile „correct or remove a cardio session“.
- `ConnectorFlowTests.Parity`: `CardioSession` mit beiden Tools. Der Negativtest behält seine künstliche bekannte Lücke mit falscher URL.
- `three_way_merge.dart`: Kommentar „Cardio (keine geprüfte JSON-Form; fremde Änderungen ergeben einen sichtbaren Konflikt)“.

## Risks / Trade-offs

- Ändern Assistent und Telefon dieselbe Einheit gleichzeitig, sieht der Nutzer einen Konflikt statt einer Zusammenführung. Bewusst wie beim Körperziel; der Fall ist selten.
- Apps unter Protokoll 15 kennen `energyMethod` nicht. Sie synchronisieren `CardioSession` aber gar nicht (`SyncResourceProtocol`), ein Schreibgerät unter 15 wird bei Cardio abgewiesen; alte Apps überschreiben die Methode also nicht.
