# Design

## Context

Siehe proposal.md und Issue #816 (Nachstellung auf `origin/main` @ `2a17eea8`). Drei Wege bauen heute den Inhalt der aktiven Übungskarte samt `CupertinoTextField` neu auf, während ein Feld fokussiert ist:

1. `WorkoutBlockCard.build` gibt für die aktive Übung `_ActiveExercisePanel`, sonst `GainerCard` zurück. Wird der letzte Satz vollständig, wechselt der Wurzeltyp.
2. `_ActiveExercisePanel` hängt `GainerGlow` nur bei `glow` ein; `glow` ist `!restShown`. Eine startende Pause entfernt den Wrapper.
3. Eine abgelaufene Pause kehrt beim nächsten vollständigen Satz in „bereit“ zurück; `GainerGlow` kommt wieder hinzu.

Das neue `EditableText` übernimmt denselben `FocusNode`; der Fokus bleibt formal, die Eingabeverbindung des alten schließt beim Entsorgen, die Tastatur geht zu. Zusätzlich ruft `_NumberInput._handleChanged` pro Tastendruck `onCommit`, und `WorkoutViewModel._editSet` löst bei jedem erstmals vollständigen Satz sofort `onSetRecorded` und `_notifyRestTimer` aus.

## Goals / Non-Goals

**Goals:**
- Stabiler Widget-Baum der Übungskarte unabhängig von aktiv, Glow und Farbwelt.
- Erfassungsfolgen eines getippten Satzes erst beim Abschluss der Eingabe, genau einmal.
- Ein gemeinsamer aktueller Satz für Screen, Live Activity und Uhr während der Eingabe.

**Non-Goals:**
- Speichern, Sync, Server, MCP: unverändert (jede gültige Eingabe wird sofort gespeichert).
- Abschluss nach Wartezeit, Neugestaltung von Satzzeile oder Uhr.
- Persistenz des „ausstehend“-Zustands: Er lebt nur im Speicher; nach einem Neustart gilt ein vollständiger Satz wie bisher als erfasst.

## Decisions

### Stabiler Baum über Eigenschaften

`WorkoutBlockCard.build` gibt immer `_ExercisePanel(active:, glow:, child:)` zurück. Das Panel baut immer `DecoratedBox → GainerCard(padding: zero) → GainerGlow(enabled:) → Padding(panelPadding)`; die Kante in Textfarbe erscheint nur bei `active` (inaktiv eine leere `BoxDecoration`, pixelgleich zur bisherigen `GainerCard`). Der Kicker sitzt in einem festen ersten Kind der Spalte, das inaktiv `SizedBox.shrink()` ist, damit Kopf und Satzzeilen ihre Position in der Spalte behalten.

`GainerGlow` bekommt `enabled` (Standard `true`) und baut immer `CustomPaint`; ohne Glow-Stil oder bei `enabled: false` ist `painter` null. So bleibt auch ein Wechsel des Glow-Stils baumstabil. `countGlows` im Test-Support zählt nur `enabled`-Flächen.

Verworfen: `GlobalKey` um den Inhalt. Das verschiebt Elemente zwischen Wrappern, behebt aber nur den Kartenwechsel und kostet mehr.

### Tippen und Abschluss trennen

- `_NumberInput` ruft pro gültiger Eingabe weiter `onCommit` (speichert sofort) und beim Verlassen nach dem abschließenden `onCommit` zusätzlich `onSettled`. `SetRow` reicht `onSettled` als `onInputSettled` durch.
- Ein fokussiertes Feld ohne eigene Eingabe seit dem Fokussieren folgt dem gespeicherten Wert (etwa „Mit Vorwerten beenden“ oder „Satz erledigt“ der Uhr) und übernimmt beim Verlassen nichts. Bisher fing der Neuaufbau beim Vervollständigen solche Werte ab; mit dem stabilen Baum würde sonst der veraltete Text den Wert überschreiben.
- Die Übungskarte ruft `WorkoutViewModel.setWeight/setRepetitions/setRir(…, typing: true)` und bei `onInputSettled` `settleSet(setId)`. Der Standard `typing: false` lässt alle anderen Aufrufer (Modelltests, Statusfeld, Uhr, Vorwerte) unverändert sofort erfassen.
- `_editSet(…, typing:)`: Wird ein Satz durch eine getippte Änderung erstmals vollständig, merkt das ViewModel ihn als ausstehend (`pendingSetId`), bevor es speichert, und ruft weder `onSetRecorded` noch `_notifyRestTimer`. Eine nicht getippte Änderung, die den Satz vollständig macht, erfasst sofort und löscht einen Ausstand desselben Satzes.
- `settleSet(setId)`: Ist der Satz ausstehend, endet der Ausstand; ist er dann vollständig, laufen `_recordedAt`, `onSetRecorded` und `_notifyRestTimer` genau einmal. Ist er wieder unvollständig, passiert nichts weiter (keine Rückmeldung).
- Höchstens ein Satz ist ausstehend. Wird ein anderer Satz ausstehend, schließt das ViewModel den vorherigen zuerst ab. Verschwindet der ausstehende Satz aus dem Training (Satz oder Übung gelöscht), endet der Ausstand ohne Rückmeldung.
- `applyPreviousValues` auf einen ausstehenden Satz (Uhr „Satz erledigt“) schließt ihn ab; so bleibt „Satz erledigt“ für den gehaltenen Satz wirksam.
- Korrektur eines fertigen Satzes, der erst unvollständig und dann wieder vollständig wird, ist ein neu vollständiger Satz und wird beim Verlassen erfasst (wie im Issue festgelegt).

### Abschlussauslöser im Screen

- Fokusverlust des Feldes: weiter, zurück, fertig, Tastatur ausblenden, Statusfeld (das Statusfeld nimmt den Fokus heute schon vor der Übernahme), Zuklappen einer Übung.
- App in den Hintergrund: Der vorhandene `WidgetsBindingObserver` des Screens ruft bei `hidden`/`paused` `settlePending()`, ohne den Fokus zu nehmen. `inactive` allein (Kontrollzentrum) schließt nicht ab. Die vorhandene Regel „Fokus nur behalten, wenn die Tastatur beim Verlassen offen war“ bleibt.
- Minimieren über „⌄“: `_close` nimmt zuerst den Fokus; der Abschluss läuft dann noch mit gültigem Kontext (volle Rückmeldung) während die Route schließt.
- „Beenden“ (Taste oder Uhr): `_finishOnce` schließt eine laufende Eingabe zuerst ab, vor Fehlwert-Rückfrage und Beenden. Rückmeldung und Pausenvorwahl kommen damit wie bisher vor dem Trainingsende, nicht danach.
- Rückfall beim Entsorgen des Screens ohne vorherigen Fokusverlust: `settlePending()` ohne Ansage; Pausenvorwahl und Signaltaste werden noch gemerkt, Haptik und Ansage entfallen, weil der Screen keinen gültigen Kontext mehr hat.

### Gehaltener aktueller Satz

- `ActiveWorkoutController` hält `pendingSetId` des aktiven Trainings (gesetzt und gelöscht vom ViewModel, mit `notifyListeners`; endet mit dem Training).
- `workout_rules.dart`: `countsAsRecorded(set, kind, {pendingSetId})`, `isBlockComplete(block, {pendingSetId})` und `nextOpenSet(workout, {pendingSetId})` behandeln den gehaltenen Satz als offen.
- Nutzer: Screen (aktueller Satz, „ALS NÄCHSTES“), Übungskarte (Haken, Tönung, Haken-Quadrat der Übung), `TrainingLiveActivityCoordinator._detailFor` und `WatchSessionCoordinator._openSet`.
- Zuklappen erledigter Übungen bleibt unverändert: Es greift erst bei einer Änderung in einer anderen Übung, also nach dem Abschluss.

### Spec-Abgleich

Die Anforderungstexte von „Zahleneingabe mit Navigationsleiste“, „Vollständiger Satz wird bestätigt“ und „Erfasster Satz wählt die Pausenart vor“ liegen knapp unter 500 Zeichen. Die neuen Pflichten stehen daher als eigene Anforderungen („Getippter Satz gilt mit Abschluss der Eingabe als erfasst“, „Tastatur bleibt beim Vervollständigen“); die bestehenden beziehen sich mit „erfasst“ auf diese Definition. Das im Issue für „Zahleneingabe mit Navigationsleiste“ vorgesehene Szenario steht in „Tastatur bleibt beim Vervollständigen“.

## Risks / Trade-offs

- [Veralteter Text in einem fokussierten Feld überschreibt einen Wert von außen] → Nur Felder mit eigener Eingabe behalten ihren Text und übernehmen ihn beim Verlassen; alle anderen folgen dem gespeicherten Wert.
- [Ausstand bleibt hängen, wenn ein fokussiertes Feld ohne Fokusverlust verschwindet] → Gelöschte Sätze beenden den Ausstand im ViewModel; jeder neue Ausstand, Hintergrund, Minimieren und Entsorgen schließen ab.
- [Rückfall beim Entsorgen ohne Haptik/Ansage] → Nur, wenn der Screen ohne vorherigen Fokusverlust verschwindet; Minimieren nimmt den Fokus vorher, „Beenden“ schließt die Eingabe vorher ab.
- [Tests, die Folgen pro Tastendruck erwarten] → Betroffene Widget-Tests verlassen das Feld vor der Prüfung; Modelltests bleiben mit `typing: false` unverändert.
- [Glow-Zählung in Tests] → `countGlows` und Glow-Finder zählen nur `enabled`-Flächen.

## Migration Plan

Reine Client-Änderung ohne Datenmigration. Rollback durch Revert des PRs.
