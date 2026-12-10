# Design

## Context

Motivation siehe proposal.md. Der Server kann beides schon speichern: `WorkoutValues.MobilityEntries` und `WorkoutValues.CardioBlocks` folgen dem Vertrag „`null` behält, leere Liste entfernt, Liste ersetzt“, `WorkoutValidation` prüft Grenzen und Katalog-IDs, `CardioBlockCompletion.DoneBy` entscheidet „erledigt“ wie die App. `GainerWorkoutWriteTools` übergibt bisher keine der beiden Listen (`log_workout`) bzw. `null` (`update_workout`) und baut das Ergebnis mit leeren Namen und ohne Cardio-Tage (`NoMobilityNames`, `NoCardioDays`). Trainings-Writes laufen über `TrainingWrites.RunWorkoutAsync` (Protokoll 15); die App führt `mobilityEntries` und `cardioBlocks` ab Protokoll 7 je als einen Wert zusammen.

## Goals / Non-Goals

**Goals:** dieselben Regeln wie die App ohne neue Server- oder App-Logik; Fehler pro Argumentposition mit eigener Meldung, bevor die Validierung des Aggregats greift; Bestätigung und Deduplizierung binden die neuen Werte.

**Non-Goals:** Änderungen an `WorkoutValues`, Handler, Sync oder App; Cardio-Blöcke im Training anlegen oder entfernen.

## Decisions

### Eingaben als eigene Records

`MobilityEntryInput(MobilityEntryId?, MobilityExerciseId?, DurationSeconds?)` und `CardioBlockCheckInput(CardioBlockId, Completed)` neben `WorkoutExerciseInput` in `TrainingWriteSupport.cs`. Flache, beschriebene Parameter wie die übrigen Trainings-Tools (Sonar-Ausnahme S107 für `src/Gainer.Api/Mcp/**`).

- Ein neuer Eintrag braucht `mobilityExerciseId`. Ohne `durationSeconds` gilt die Standarddauer des Katalogeintrags, wie beim Hinzufügen in der App.
- Ein behaltener Eintrag (`mobilityEntryId`, nur `update_workout`) behält ausgelassene Felder wie behaltene Übungen. „Je Seite“ kommt aus dem Katalog, sobald sich die Katalog-ID ändert, sonst bleibt der gespeicherte Wert (Snapshot wie in der App).
- Verworfen: „je Seite“ als Argument (das Issue legt den Katalog fest) und Pflicht-Dauer (die App hat einen Standard).

### Hilfsklassen statt weiterer Logik im Tool

`WorkoutMobilityEntries` (Auflösen gegen den Katalog, Beschreibung für Bestätigung, Deduplizierung und Text) und `WorkoutCardioBlocks` (Plan-Blöcke kopieren, Haken setzen, Beschreibung und Text) als `internal static` Klassen nach dem Muster von `PlanCardioBlocks`. So bleibt die kognitive Komplexität der Tool-Methoden unter der Sonar-Grenze 15 und die Regeln sind an einer Stelle.

### Katalog einmal laden

`IMobilityCatalogQueries.ListAsync(new MobilityCatalogFilter())` liefert den kleinen, globalen Katalog ohne Paging. Ein Aufruf mit `mobilityEntries` oder mit gespeicherten Einträgen lädt ihn einmal und nutzt ihn für Auflösung und Namen im Ergebnis. Eine unbekannte ID ist ein Tool-Fehler `mobilityEntries[i]: No mobility exercise with ID <id>; search_mobility_exercises lists them.` Grenzen (höchstens 50, 5 bis 1800 s) prüft das Tool selbst mit Position, damit der Fehler nicht als allgemeiner Validierungsfehler erscheint.

### Cardio-Blöcke in `log_workout` aus dem Plan

Wie `WorkoutCardioBlock.fromPlan` in der App (`workout_rules.dart`) kopiert der Server Lage, Art, Sportart, Zieldauer und Intensität mit neuer ID. `completedCardioBlockIds` nennt Plan-Block-IDs, weil die Trainings-IDs vor dem Anlegen unbekannt sind. Ohne Plan oder mit einer ID, die nicht zum Plan gehört, ist das Argument ein Tool-Fehler. Ohne das Argument sind alle Blöcke offen; eine Einheit derselben Sportart am Tag erledigt sie über `DoneBy` ohne Speicherung.

### Haken in `update_workout`

`cardioBlocks` ändert nur `Completed` der genannten gespeicherten Blöcke; Liste und Reihenfolge bleiben. Unbekannte oder doppelte IDs sind Tool-Fehler. Ist ein Block durch eine Einheit erledigt (`DoneBy == cardioSession`), bleibt sein gespeicherter Haken wie in der App (`toggleCardioBlock` ändert dann nichts):

- `completed: false` ergibt einen Tool-Fehler, der Block, Sportart und Tag nennt („… ist erledigt durch die Cardio-Einheit vom 09.12.2026; der Haken lässt sich wie in der App nicht zurücknehmen.“). Der Aufruf ändert dann nichts, auch keine anderen Felder, damit kein halber Stand entsteht. Die Meldung ist deutsch, weil der Assistent sie dem Nutzer weitergibt.
- `completed: true` ist dort nichts zu tun und zählt nicht als Änderung.
- Verworfen: Status `Unchanged` mit Hinweis. Er würde andere Änderungen desselben Aufrufs still verwerfen und widerspricht der Bedeutung „hatte schon diese Werte“.

Die Cardio-Tage des Trainings liest das Tool vor dem Schreiben (der Tag ändert sich hier nicht). Für `log_workout` gibt es dafür eine Variante von `GainerMcpTools.CardioDaysAsync` mit Startzeit und Blockanzahl, weil vor dem Anlegen noch kein Snapshot existiert.

### Bestätigung, Unverändert-Prüfung und Deduplizierung

Die Bindung `{workoutId}|{version}|{after}` und der Vergleich auf „unverändert“ enthalten zusätzlich Mobilitätseinträge (ID-Token über `StableIds`, Katalog-ID, Dauer, je Seite) und Haken (Block-ID, `Completed`). `Changes` nennt `Dehnen & Mobilität: <Name> <Dauer> s[ je Seite]`, `<Name> <Dauer> s[ je Seite] entfernen` bzw. die Reihenfolge, und `Cardio <Sportart> <Zieldauer> min <vorher|danach> (<Art>[, <Intensität>]) abhaken` bzw. `Haken zurücknehmen`. Ein Block heißt dabei wie in der Plan-Zusammenfassung und wie seine Zeile in der App; zusammen mit Dauer und „je Seite“ bei Mobilitätseinträgen bleiben nur Einträge und Blöcke gleich benannt, die sich in nichts Sichtbarem unterscheiden. Die Reihenfolge nennt die Frage nur, wenn sonst nichts geändert ist (wie bei den Übungen); die Bindung deckt sie immer ab. Der Schlüssel von `log_workout` enthält Katalog-ID und Dauer je Eintrag in Reihenfolge und die sortierten `completedCardioBlockIds`; erzeugte IDs bleiben draußen.

### Ergebnis

Beide Tools bauen das Ergebnis mit `GainerMcpTools.Workout` aus echten Namen und Cardio-Tagen; `NoMobilityNames` und `NoCardioDays` entfallen. Die Zusammenfassung von `log_workout` nennt zusätzlich die Mobilitätseinträge und alle Cardio-Blöcke, die erledigten mit „erledigt“.

## Risks / Trade-offs

- [Eine Einheit wird nach der Bestätigung importiert und erledigt den Block] → Ein danach gespeicherter Haken von Hand schadet nicht: `DoneBy` meldet weiter `cardioSession`, wie die App.
- [`log_workout` mit Plan übernimmt jetzt Blöcke, die vorher fehlten] → gewollt (Toolvertrag „as if it had been recorded in the app“); die Blöcke zählen nie in Sätze, Volumen oder Rekorde.
- [Ein alter Assistent sendet `mobilityEntries` nicht] → `null` lässt die gespeicherten Einträge wie bisher unverändert.

## Migration Plan

Keine Migration und keine Protokollerhöhung. Rollback durch Zurücksetzen des Commits; gespeicherte Einträge und Haken sind gewöhnliche Trainingsdaten, die die App schon kennt.
