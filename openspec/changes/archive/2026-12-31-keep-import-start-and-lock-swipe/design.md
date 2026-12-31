# Design

## Context

- `_startChosen` in `imported_workout_sheet.dart` beginnt bei jedem Öffnen mit `false`.
- Nur die Kachel „+“ zeigt das Laden der Bildauswahl; bei 10 Bildern entfällt sie.
- `_removing` in `training_import_review_screen.dart` wird erst in `confirm` gesetzt. `Dismissible` ruft es nach dem Hinausgleiten auf, etwa 60 ms nach dem Loslassen.

## Goals / Non-Goals

**Goals:** Die drei Fälle beheben, mit vorhandenen Bausteinen und Zuständen.

**Non-Goals:** Neue Gestaltung, geänderte Bewegung, geändertes Verhalten anderer Listen.

## Decisions

- **`startChosen` in `ImportedWorkoutTime`, Vorgabe `false`.** Der Merker gehört zur Zeit und reist mit ihr durch den Entwurf. `suggest` und die Serverantwort lassen ihn auf `false`. Ein eigenes Feld im Plan müsste jede Kopie getrennt mitführen.
- **`isLoading` an „Andere Bilder wählen“ nur ohne Kachel „+“** (`isChoosing && !canAdd`). So gibt es immer genau eine Ladeanzeige. `GainerPillButton` sperrt sich dabei und heißt für VoiceOver „Andere Bilder wählen, lädt“.
- **`GainerSwipeNotification` aus `Dismissible.onUpdate`.** Sie steigt im Baum nach oben, `atRest` ist bei Verschiebung 0 wahr. Ein neuer Parameter überschritte die Grenze von 7 (S107). Andere Nutzer des Bausteins hören nicht zu.
- **`_removing` folgt nur dieser Meldung.** Der Prüfschirm hört je Plan zu und ruft `setState` nur bei einem Wechsel auf. `confirm` prüft nur noch, ob gespeichert wird. Eine zweite Quelle für den Zustand entfällt. Jede Änderung des Entwurfs verwirft Ids von Plänen, die es nicht mehr gibt, auch nach dem Entfernen über das Menü.
- **Ein verschobener Plan bleibt am Leben.** Die Liste verwirft Zeilen weit außerhalb des Bildes, `Dismissible` hält sich nur während einer Animation. Ohne eigenes Keep-alive bliebe das Zurückgleiten ungemeldet und die Übernahme gesperrt. `_SwipeWatcher` hält die Zeile, solange sie verschoben ist.

Betroffen ist nur die UI samt Entwurf im Speicher; lokale Persistenz, Sync, API, Analytics und AI bleiben unverändert. Keine neue Dependency.

## Risks / Trade-offs

- [Die Übernahme ist auch bei einem abgebrochenen Wischen kurz gesperrt] → Sie ist frei, sobald der Plan wieder an seinem Platz liegt.
- [Der gemeinsame Baustein ändert sich] → Ohne Zuhörer hat die Meldung keine Wirkung; die Tests der übrigen Listen laufen mit.
