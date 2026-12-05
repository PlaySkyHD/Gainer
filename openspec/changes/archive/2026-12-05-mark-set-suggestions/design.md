# Design

## Context

`SetRow` reicht `draft = current && !recorded` an `_NumberInput` weiter; `_placeholderStyle` zeigt den Vorwert im aktuellen Satz deshalb wie einen eigenen Wert (`readoutM`, Textfarbe). Der Vorwert ist ein `CupertinoTextField.placeholder`, der eigentliche Text liegt im Controller von `_NumberInputState`. Gültige Eingaben meldet `_handleChanged` sofort, unvollständige („102,“) und ungültige nicht; `widget.text` hinkt dem angezeigten Text dann hinterher. Datenfluss (`previousValuesFor` → `WorkoutViewModel.previousValues` → `WorkoutBlockCard._buildSetRow` → `SetRow`) und Übernahme (`_settledSet` → `applyPreviousValues`) bleiben unverändert.

## Goals / Non-Goals

**Goals:**
- Vorschläge in jedem offenen Satz dezent und je Feld als „Vorschlag“ gekennzeichnet, unabhängig von Fokus und aktuellem Satz.
- Kennzeichnung und Ansage folgen dem angezeigten Controllertext, nicht dem gespeicherten Wert.
- Keine Zeilensprünge während der Eingabe.

**Non-Goals:**
- Keine Änderung an Vorwertsuche, Speicherung, Sync, Backend oder Beenden-Dialog; keine RIR-Vorschläge; keine Animation.

## Decisions

- **Platzhalterstil ohne `draft`:** `_NumberInput` verliert den Parameter `draft`; der Platzhalter nutzt immer `readoutMPlaceholder` und `placeholderText`. `current` bleibt in `SetRow` für Kontur, Satznummer, Haken und „zuletzt …“-Fuß.
- **Zustand aus dem Controller:** `_NumberInputState` hört auf seinen Controller und baut neu, wenn sich „Text leer“ ändert. Damit verschwindet die Kennzeichnung beim ersten Zeichen, auch bei „102,“ oder einer ungültigen Eingabe, und kehrt nach vollständigem Löschen zurück. Alternative `widget.text` verworfen: wird bei unvollständigem/ungültigem Text nicht aktualisiert.
- **Beschriftung im Randbereich:** Das Feld (42 pt) sitzt in 5 pt Rand oben und unten. In Zeilen mit reservierter Beschriftung ersetzt die Beschriftungszeile den unteren Rand; sie steht außerhalb der Eingabefläche, zentriert zur Feldspalte. `SetRow` reserviert den Platz für alle Wertfelder einer offenen Zeile, sobald es einen Gewichts- oder Wiederholungsvorwert gibt; leere Plätze bleiben unsichtbar (`Visibility` mit `maintainSize`), damit Felder einer Zeile bündig bleiben. Ein Tipp auf die Beschriftung fokussiert wie der bisherige Rand das Feld. Eine Fehlermeldung ersetzt die reservierte Zeile, damit sie nicht doppelt Platz nimmt.
- **Semantik:** Das bestehende `Semantics(label:, value:)` bekommt den Wert „Vorwert 100, Vorschlag, noch nicht eingetragen“; die sichtbare Beschriftung liegt in `ExcludeSemantics`.

## Risks / Trade-offs

- Offene Zeilen mit Vorwert werden um die Beschriftungshöhe abzüglich 5 pt höher → Goldens des Trainings ändern sich; die Large-Text-Prüfung (erster Satz im ersten Bild bei 320 × 568, Textgröße 2,0) muss weiter halten. Gegenmaßnahme: gezielte Golden-Aktualisierung über `goldens.yml`, bestehende Tests prüfen.
- Beim Erfassen des letzten Pflichtwerts entfällt die reservierte Zeile; das ist vom Issue gewollt (erfasste Sätze ohne Vorschlagszeile).
