# Design

## Context

Der Rhythmus ist eine synchronisierte Ressource (`TrainingSchedule` mit Slots, Verschiebungen, Ausnahmen), die App und Server mit derselben reinen Projektion auswerten (`TrainingScheduleProjection` in C# und `training_schedule.dart`, gemeinsame Fixture `contracts/fixtures/training-schedule.json`). Jede Mutation überträgt den vollständigen Stand (`SaveTrainingSchedule`). Die Projektion arbeitet tagesweise; `TrainingScheduleQueries.ProjectionAsync` lädt nur Trainings im angefragten Fenster. Die automatische Tagesart der Ernährung kommt aus der Projektion (`AutomaticDayKind`). Ältere Apps scheitern an einem unbekannten Modus (`UnknownWireValueException` → `UnreadableSyncSnapshotException`). Motivation siehe proposal.md.

## Goals / Non-Goals

**Goals:**
- Reihenfolge als dritter Wert desselben Ressourcentyps, ohne neue Ressource.
- „Als Nächstes“ und Wochenfortschritt in App und Server aus denselben Regeln, über dieselbe Fixture geprüft.
- Alte Apps fail-closed über die bestehende Protokollsperre.

**Non-Goals:**
- Keine Änderung der Tagesprojektion für Zyklus und Feste Tage.
- Kein serverseitiger Hintergrundjob, keine Benachrichtigung.

## Decisions

1. **Modus `sequence` im bestehenden `TrainingSchedule`.** Slots tragen die Reihenfolge (`Position`, `PlanId` Pflicht). Neue nullable Felder `NextPlanId`, `NextSetAtUtc`, `WeeklyGoal`, nur bei `sequence` gesetzt (Validierung und DB-Check). Alternative: eigene Ressource wie die alte Rotation – verworfen, „genau ein Rhythmus“ bliebe nicht garantiert.
2. **Tagesprojektion ignoriert `sequence`.** `RawSlotOn` liefert für `sequence` immer „kein Slot“, damit `Day`, `NextPlannedAfter`, Missed-Status und `AutomaticDayKind` ohne Sonderfälle das Verhalten „ohne Rhythmus“ zeigen. So ergibt sich die geforderte Tagesart ohne Regeländerung.
3. **`NextInSequence()` als eigene Projektionsmethode.** Eingabe sind dieselben Workouts wie bisher. Regel: letztes beendetes, nicht gelöschtes Training `W` (größtes `EndedAtUtc`, bei Gleichstand größte ID) mit `SourcePlanId` in der Slot-Liste; gilt `NextPlanId` aktiv und (`W` fehlt oder `NextSetAtUtc > W.EndedAtUtc`), ist es der Plan; sonst der nächste aktive Plan nach `W`s Position zyklisch; sonst der erste aktive. Ergebnis: Plan-ID oder null.
4. **Laden statt Fenster-Sonderweg.** Statt eines neuen Eingabefelds ergänzen die Abfragen die Workout-Liste: `TrainingScheduleQueries.ProjectionAsync` lädt bei `sequence` zusätzlich das jüngste beendete Training aus einem Plan der Liste und alle beendeten Trainings ab Montag der Woche von `today`. Zusätzliche Trainings verändern die Tage außerhalb des Fensters nicht, weil die Projektion tageweise gruppiert. Die App lädt bereits alle Trainings.
5. **`WeekProgress()`**: Anzahl lokaler Tage von Montag der Woche von `Today` bis `Today` mit beendetem Training; Ziel aus `WeeklyGoal`; null ohne Ziel oder außerhalb `sequence`.
6. **Aktionen als Rhythmus-Snapshot.** „Überspringen“ und „Als Nächstes festlegen“ schreiben `NextPlanId` und `NextSetAtUtc = jetzt` in den Rhythmus und senden ihn wie jede Änderung. `ValidFrom` bleibt unverändert, weil sich weder Modus noch Slots ändern. Drei-Wege-Merge behandelt `nextPlanId`+`nextSetAt` und `weeklyGoal` wie die Slots als je einen Wert.
7. **Protokoll 11.** `SyncResourceProtocol.ProtocolEleven`, `CurrentVersion = 11`, `TrainingSchedule` verlangt 11 (Vorbild `CardioSession` → 9). Connector-Schreibzugriffe auf den Rhythmus verlangen Protokoll 11 (eigene Konstante neben `TrainingWriteSupport.Protocol`). Dart `nativeSyncProtocolVersion = 11`.
8. **Datenbank.** Neue Migration: `CK_training_schedules_mode` um `sequence`, neue Spalten mit Check `("Mode" = 'sequence') OR ("NextPlanId" IS NULL AND "NextSetAtUtc" IS NULL AND "WeeklyGoal" IS NULL)`, `("NextPlanId" IS NULL) = ("NextSetAtUtc" IS NULL)`, `"WeeklyGoal" BETWEEN 1 AND 7`. Kein Fremdschlüssel auf Pläne (wie Slots, Eigentum prüft der Handler).
9. **UI.** Bestehender `GainerSegmentedControl` mit drittem Segment; Reihenfolge-Editor als Liste mit vorhandenem Reorder-Muster; Heute-Karte und Übersicht-Panel nutzen die bestehenden Bausteine und eine neue Zustandsableitung „Als Nächstes“. Tagesaktionen über das bestehende Pull-down-Menü mit Untermenü. Keine neuen Animationen.

## Risks / Trade-offs

- [Alte Apps verlieren den Rhythmus-Sync bis zum Update] → bestehender `upgrade_required`-Ablauf; private Beta, Update per TestFlight.
- [Gerätezeit bei `NextSetAtUtc` weicht ab] → Vergleich nur gegen `EndedAtUtc` desselben Nutzers; Abweichungen wirken höchstens bis zum nächsten beendeten Training.
- [Zusätzliche Abfrage pro Projektion] → nur bei `sequence`, ein indizierter `ORDER BY EndedAtUtc DESC LIMIT 1`.

## Migration Plan

Migration ist additiv (Spalten nullable, Check erweitert). Rollback: vorherige Version deployen funktioniert, solange kein Rhythmus `sequence` gespeichert wurde; sonst zuerst auf Zyklus umstellen.
