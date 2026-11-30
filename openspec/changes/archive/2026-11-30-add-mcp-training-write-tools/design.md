# Design

Grundlage ist das Design von `add-mcp-write-tools` (archiviert unter `openspec/changes/archive/2026-11-30-add-mcp-write-tools/design.md`): Fast-Forward beim Senden, Drei-Wege-Merge beim Ziehen, `IConnectorWriter` mit Sperre des Sync-Zustands, Bestätigung per MRTR oder Token, Deduplizierung anhängender Aufrufe. Hier steht nur, was für Training und Übungen hinzukommt.

## Entscheidungen

### Protokoll 7 und Mindestprotokoll je Schreibvorgang

Eine App mit Protokoll 6 führt nur Ernährung, Wasser und Check-ins zusammen. Würde der Server einen Plan ändern, während sie wartende Planänderungen hat, entstünde ein sichtbarer Konflikt. Deshalb:

- `IConnectorWriter.WriteAsync` hat eine Überladung mit Mindestprotokoll; die bisherige ruft sie mit 6 auf. Die Trainings-Tools verlangen 7 (`SyncResourceProtocol.ProtocolSeven`, `SyncProtocol.TrainingMergeVersion`).
- Die Ablehnung lautet wie bisher „update the app“. Ohne Schreibgerät darf der Server schreiben, ohne Sync-Zustand nicht.
- Kein neuer Ressourcentyp: Apps mit Protokoll 5 und 6 synchronisieren weiter.

### Merge-Regeln der Trainingstypen

| Typ | Listen mit ID | Als ein Wert | Wächter |
|---|---|---|---|
| `training-plan` | `entries` je `entryId` | Notizen, Satzzahlen je Eintrag (Felder) | fremd archiviert gegen eigene Änderung |
| `workout` | `exercises` je `workoutExerciseId` | `sets` einer Übung | – |
| `training-schedule` | – | `slots`, `shifts`, `exceptions` | neuer Rhythmus (Modus, Slots, oder Anker bzw. Gültig-ab mit geleerten Verschiebungen und Ausnahmen) gegen Verschiebung oder Ausnahme der anderen Seite |
| `custom-exercise` | – | Muskellisten | fremd archiviert gegen eigene Änderung |

- Normalisiert wird über das Domänenmodell (`fromJson`/`toJson`) mit dessen Prüfung (`validateTrainingPlan`, `validateWorkout`, `validateCatalogExercise`). Zeitformate von Server und App gleichen sich so an.
- Die Sätze einer Übung bleiben ein Wert: Haben beide Seiten Sätze derselben Übung geändert, ist es ein Konflikt. Satz-IDs je Position zusammenzuführen hätte Sätze verschiedener Herkunft gemischt.
- Plan- und Trainingslisten tragen kein `position`; ihre Reihenfolge folgt dem eigenen Stand, `sortOrder` des Plans ist ein Feld.
- Archivieren sendet nur ID und Basis. Archiviert die fremde Seite, während eigene Änderungen warten, gingen diese still verloren; das ist ein Konflikt wie bei Gerichten. Haben beide Seiten archiviert, ist es kein Konflikt. Entspricht der zusammengeführte Stand dem fremden, entfallen die wartenden Einträge, statt denselben Stand erneut zu senden (der Server lehnte ein zweites Archivieren ab).
- Ein neuer Rhythmus verwirft Verschiebungen und Ausnahmen. Ersetzt nur eine Seite Modus oder Slots, oder ändert sie Anker oder Gültig-ab und leert dabei Verschiebungen und Ausnahmen (gleiche Slots mit anderem Startslot), und verschiebt oder verlegt die andere, passte das Zusammengeführte zu keinem Stand; das ist ein Konflikt. Das Verdichten alter Stände verschiebt Anker und Gültig-ab auch, behält aber jüngere Verschiebungen und Ausnahmen und zählt deshalb nicht als neuer Rhythmus.

### Schreib-Tools

- Die Tools bauen den vollständigen Stand wie die App: neuer Plan mit Vorwertquelle `exercise` und 3 Arbeitssätzen je Eintrag; Training aus einem Plan mit dessen Namen und Vorwertquelle, sonst „Training“ und `exercise`; Übungsname und -typ als Snapshot; Satztyp `normal` ohne Angabe; Rhythmus ab heute (bis 7 Tage später) mit Anker aus dem Startslot, wobei ein neuer Rhythmus Verschiebungen und Ausnahmen verwirft; Tagesaktionen und Verschieben des Zyklus wie in der App, das Verschieben ab einem Tag addiert sich.
- **IDs bleiben.** Einträge, Übungen eines Trainings und Sätze (je Position) behalten ihre ID, wenn der Aufruf sie nennt; Supersets behalten ihre ID, wenn der Aufruf sie als Kennzeichen übergibt. Sonst sähe die App jede Serveränderung als vollständigen Ersatz und meldete Konflikte zu unveränderten Einträgen.
- **Rhythmus-Slots.** Ein archivierter Plan darf nur in einem Slot stehen, den der gespeicherte Rhythmus schon mit ihm hat; sonst wäre der Slot still ein Ruhetag.
- **Bestätigung und Bindung.** Ändern, Archivieren, Löschen, Ersetzen des Rhythmus und Zusammenführen brauchen die Bestätigung. Die Bindung enthält Ressource, Version und den vollständigen neuen Stand; neu erzeugte IDs gehen als Platzhalter in Reihenfolge ihres Auftretens ein, damit der zweite Aufruf dieselbe Bindung ergibt. In der Schreibtransaktion liest das Tool die Ressource erneut und bricht ab, wenn sich die Version seit der Bestätigung geändert hat.
- **Anhängen ohne Bestätigung:** `log_workout`, `reschedule_workout`, `shift_training_schedule`, `reorder_training_plans` und Neuanlagen. `log_workout`, `shift_training_schedule` und das Anlegen mit `save_training_plan` laufen über die Deduplizierung, weil eine Wiederholung doppelt einträgt, doppelt verschiebt oder einen zweiten Plan anlegt; `reschedule_workout` und `reorder_training_plans` ergeben bei Wiederholung `Unchanged`.
- **Namen.** Übungen werden wie in `get_exercise_context` aufgelöst, Pläne per ID oder exaktem Namen eines aktiven Plans. Mehrdeutige Namen ergeben einen Tool-Fehler mit den Kandidaten des Nutzers; die Zusammenfassung nennt die aufgelösten Namen. Eine neue eigene Übung darf nicht den Namen einer aktiven Übung tragen.
- **Laufendes Training.** `IConnectorWriteSession` lehnt ab, ein Training ohne Ende anzulegen, ein gespeichertes Training ohne Ende zu ändern oder zu löschen und eine Übung zusammenzuführen, die ein solches Training nutzt (die Zusammenführung schriebe es sonst um). Die Tools prüfen dasselbe vorab für eine verständliche Meldung.
- **Lesen in der Transaktion.** `ITrainingScheduleQueries.GetStoredAsync` liefert den Rhythmus mit ID und Version (sonst die Löschmarke, die die App mit derselben ID neu anlegt). `ProjectionAsync` nutzt eine laufende Transaktion, statt eine eigene zu öffnen. Übungen löst `IExerciseCatalogQueries.LookupAsync` vor dem Schreiben auf; der Handler prüft ihre Verfügbarkeit erneut.

## Risiken

- **Merge-Fehler bei Trainings** verlieren Sätze. Gegenmaßnahme: Sätze einer Übung nur als Ganzes, Unit-Tests je Typ, Sync-Test für einen Plan.
- **Falsche Übung durch Namensauflösung.** Die Zusammenfassung nennt jede aufgelöste Übung; der Skill verlangt, sie zu prüfen.
- **Unerwünschte Pläne.** Anweisungen und Skill verbieten ungefragte Pläne und verlangen, von Gainers Empfehlung auszugehen.
