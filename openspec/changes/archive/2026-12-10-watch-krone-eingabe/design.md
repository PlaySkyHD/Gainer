# Design

## Context

Motivation siehe proposal.md. Seit #821 entscheidet `GainerWatchScreen.make` (geteilter Swift-Code, nur Foundation) je Zustand, was die Uhr zeigt; die Views zeichnen nur. „Satz erledigt“ sendet `completeSet` mit Session- und Satz-ID; das iPhone (`WatchSessionCoordinator._completeSet`) füllt dann die leeren Felder aus dem Vorwert über den offenen Trainingsscreen (`WorkoutScreenLink.applyPreviousValues`) oder ein kurzlebiges `WorkoutViewModel`. Satzzeiten setzt `WorkoutViewModel.edit` zentral (`stampSetCompletionTimes`, #804); ein Satz mit laufender Eingabe (#816, `pendingSetId`) bleibt offen, bis `settleSet` sie abschließt. `ActiveWorkoutController.active` spiegelt den gespeicherten Stand und meldet jede Änderung. Swift für watchOS baut nur in der CI; geteilte Logik lässt sich lokal im `swift:6.1`-Container prüfen.

## Goals / Non-Goals

**Goals:**
- Die gesamte Eingaberegel (Startwerte, Fokus, Schritte, Einrasten, Grenzen, Hinweise, kg/lb, Formatierung, Übernahme) liegt in reinem, testbarem Swift-Code; die Views binden nur Krone, Fokus und VoiceOver daran.
- Das iPhone speichert Uhrwerte über denselben Weg wie eine Eingabe am iPhone (Satzzeit, Pausenvorwahl, Rückmeldung, Live Activity).

**Non-Goals:**
- Keine persistente Speicherung von Entwürfen oder Änderungszeiten, kein Sync-, API- oder Backend-Anteil, keine neue Haptik.

## Decisions

### UI (Uhr)

- **Entwurf `GainerWatchSetDraft` (neue Datei `ios/Shared/GainerWatchSetDraft.swift`):** hält Satz-ID, Übungsart, Einheit, Gewicht in kg, Wiederholungen, Zeit der letzten Drehung und den aktiven Grenzhinweis. `adopting(_:state:)` wendet die Übernahmeregel an: neuer Satz oder kein Entwurf → Startwerte des iPhones; ohne eigene Drehung → jeder neue iPhone-Wert; mit Drehung nur, wenn `valuesChangedAtMs` gleich oder später liegt (gleiche Zeit gilt für das iPhone), dann ohne eigene Drehung weiter. Unbekannte Übungsart oder Einheit ergibt keinen Entwurf; die Uhr zeigt dann „Satz bereit“ aus #821. Alternative „Entwurf in der View“: verworfen, weil die Regeln dann nur auf dem Gerät prüfbar wären.
- **Krone:** Jedes Feld hat eine Skala in Anzeigeeinheit (kg 0,5 von 0 bis 10000, lb 1 von 0 bis 22046, Wdh. 1 von 1 bis 10000). Die View bindet `digitalCrownRotation` an einen eigenen Rohwert (nicht an den Feldwert), damit kleine Drehungen sich aufsummieren, auch wenn das System Zwischenwerte meldet. `turn(_:crown:at:)` vergleicht den Rohwert mit dem aktuellen Feldwert: Erreicht er die nächste Stufe darüber, gilt die letzte erreichte Stufe nach oben, erreicht er die nächste darunter, die letzte nach unten, dazwischen bleibt der Wert (Hysterese, damit ein kleiner Rückweg nicht springt). So springt ein Start bei 81,25 mit der ersten Raste auf 81,5 bzw. 81. `step(_:by:at:)` geht für VoiceOver genau eine Stufe. Die Skala der Krone reicht eine Stufe über beide Grenzen hinaus: Ein Rohwert jenseits der Grenze hält den Wert an der Grenze, zeigt den Hinweis und setzt den Rohwert zurück. Ein leeres Feld bekommt mit der ersten Raste die Untergrenze (0 kg bzw. 1 Wdh.). `isContinuous: false`, Haptik an, Empfindlichkeit `.high` für Gewicht, `.medium` für Wdh. Alternative „Binding direkt auf den Feldwert mit Rundung im Setter“: verworfen, weil die Rundung jede Teildrehung auf den alten Wert zurücksetzen kann.
- **Schritt für VoiceOver:** `step(field:by:)` geht genau eine Stufe in Drehrichtung mit denselben Grenzen und Hinweisen; `accessibilityAdjustableAction` ruft sie auf. Hinweise sagt `AccessibilityNotification.Announcement` an (ab watchOS 10, Gainer verlangt watchOS 10).
- **Anzeige:** `GainerWatchScreen.make` erhält den Entwurf und baut daraus `Main.setEntry` mit Satzpunkten, Position, der Zeile (Hinweis bis 2 s nach der Grenze, sonst „zuletzt …“, ohne Vorwert „Mit Krone einstellen“), den Feldern (Beschriftung, Wert oder „–“, VoiceOver-Beschriftung und -Wert, Skala) und dem Fokus-Start. „Satz erledigt“ ist nur aktiv, wenn die Pflichtwerte stehen; Erreichbarkeit und ausstehender Befehl sperren ihn wie in #821. `refreshAt` endet mit dem Hinweis, damit die Zeile ohne neuen Zustand zurückwechselt. Formatierung wie `formatWeight` (Komma, höchstens zwei Nachkommastellen, ohne Tausenderpunkt wie im Eingabefeld am iPhone); die Grenzhinweise nennen die Zahl genauso („Höchstens 10000 kg“, Wortlaut aus dem Issue).
- **Views (`WatchViews.swift`):** `WatchSetEntryView` zeichnet die Felder nebeneinander (große Schrift: untereinander in voller Breite) mit `focusable`, `@FocusState`, eigener grüner Umrandung für das Feld mit Fokus und `digitalCrownRotation` am Feld mit Fokus. In Standardgröße liegt der Fokus immer auf einem Feld (Start laut Entwurf, Antippen wechselt), in Bedienungshilfen-Größen zu Beginn auf keinem (Antippen legt ihn auf das Feld, erneutes Antippen gibt die Krone dem Scrollen zurück). Abgedunkelt: Werte gedimmt, keine Umrandung, Drehungen ändern nichts. Die horizontale Seitenansicht aus #821 bleibt.
- **`WatchPhoneLink`:** hält `draft` (veröffentlicht, nur im Speicher), wendet bei jedem Zustand die Übernahmeregel an und sendet bei „Satz erledigt“ mit Entwurf `weightKg` (nicht bei Übungen ohne Gewicht), `repetitions` und `editedAtMs`.

### Vertrag

- `GainerWatchState.setInput: GainerWatchSetInput?` mit `exerciseKind`, `weightUnit` (Strings, damit eine neue Übungsart nicht den ganzen Zustand bricht), `weightKg`, `repetitions`, `previousText`, `valuesChangedAtMs`; `GainerWatchMessage.weightKg`, `repetitions`, `editedAtMs`. Schema bleibt 1, kein neuer Befehlswert (ein altes iPhone verwürfe sonst die ganze Nachricht). Pigeon: `PlatformWatchSetInput`, `PlatformWatchState.setInput`, `PlatformWatchCommand.weightKg`/`repetitions`/`editedAtUtcEpochMilliseconds`.
- `NativeWatchConnectivity` reicht `setInput` nur für Krafttraining mit Satz-ID durch, setzt unplausible Startwerte (nicht endlich, negativ, über den Grenzen) auf nil und verwirft einen Befehl mit nicht endlichem Gewicht ganz; eine nicht positive Drehzeit gilt als keine Drehung.

### Fachdaten (iPhone, Dart)

- **Startwerte** im Coordinator je Feld: Wert am iPhone, Vorwert derselben Position, Wert des letzten erfassten Satzes desselben Satztyps vor dem offenen Satz in derselben Übung, sonst nil. Gleicher Satztyp, damit ein Aufwärmsatz nicht den ersten Arbeitssatz vorbelegt (Regel „Vorwerte je Position innerhalb des Satztyps“). Übungen ohne Gewicht bekommen kein Startgewicht. `previousText` aus `previousSetText`, das dafür von `set_row.dart` nach `previous_values.dart` wandert.
- **Änderungszeiten:** Der Coordinator vergleicht bei jeder Meldung von `ActiveWorkoutController` Gewicht und Wiederholungen je Satz-ID mit dem zuletzt gesehenen Stand und merkt bei Abweichung seine Uhrzeit. Beim ersten Blick auf ein Training gibt es keine Zeiten; ein neues Training verwirft sie. Getippte Werte mit laufender Eingabe sind gespeichert und zählen dadurch mit ihrer Zeit. Eigene Speicherungen aus Uhrbefehlen zählen ebenfalls; das betrifft nur den schon abgehakten Satz.
- **Prüfung** vor jeder Änderung: Wiederholungen vorhanden und 1–10000, Gewicht, falls vorhanden, endlich und 0–10000 kg; sonst wird der ganze Befehl verworfen. Ein Befehl ohne Werte nimmt den bisherigen Weg (`applyPreviousValues`).
- **Entscheidung:** Die Uhr gewinnt, wenn ihre Drehzeit nach der iPhone-Änderung liegt oder es keine iPhone-Änderung gibt; ohne Drehung gewinnt sie nur ohne iPhone-Änderung. Nächster offener Satz: Gewinnt die Uhr, ersetzen ihre Werte beide Felder, sonst bekommen nur leere Felder ihre Werte. Schon erfasster Satz: nur mit Drehzeit nach der iPhone-Änderung (oder ohne bekannte iPhone-Änderung), sonst verworfen. Jeder andere Satz wird verworfen.
- **Ort der Regeln:** Änderungszeiten (`WatchSetChangeTracker`), Prüfung (`validWatchValues`), Entscheidung (`watchValuesWin`) und Startwerte (`watchSetInput`) liegen als reine Dart-Funktionen in `data/services/native/watch_set_values.dart`, damit sie ohne Coordinator testbar sind und der Coordinator unter der Komplexitätsgrenze bleibt.
- **Speichern:** `WorkoutViewModel.applySetValues(blockId, setId, values, {onlyEmpty})` schließt wie `applyPreviousValues` zuerst die laufende Eingabe (`settleSet`), führt Ersetzen bzw. Auffüllen auf dem aktuellen Stand des ViewModels aus (nicht auf dem gespeicherten Stand des Coordinators, damit eine gerade getippte Änderung nicht überschrieben wird), ignoriert bei Übungen ohne Gewicht das Gewicht, lässt RIR und Notiz unberührt und ändert nichts, wenn das Ergebnis den Satz nicht erfasst. Ein schon erfasster Satz bleibt erfasst, `stampSetCompletionTimes` behält seine Satzzeit. Der offene Screen bekommt dafür `WorkoutScreenLink.applySetValues`.

### Lokale Persistenz, Sync, API, Analytics, AI

Nicht betroffen: Werte landen über den bestehenden Speicherweg des Trainings (`commitMutation`) mit denselben Feldern; keine neue Spalte, kein neues Sync-Feld, `nativeSyncProtocolVersion` bleibt. Keine MCP- oder Backend-Änderung.

## Risks / Trade-offs

- [Die Krone meldet beim Fokus einen eingerasteten Wert ohne Drehung, etwa bei einem Start zwischen zwei Stufen] → Der Wert springt auf eine Nachbarstufe und zählt als Drehung; selten (nur bei frei getippten Gewichten wie 81,25). Nachweis auf dem Gerät nach dem Merge.
- [Abweichende Geräteuhren vertauschen zwei Änderungen, die nur Sekunden auseinanderliegen] → Vom Issue hingenommen; kein Dialog.
- [Ein Satzzustand ist auf der Uhr veraltet, während das iPhone den Satz schon erfasst hat] → Regel „schon erfasst“ ändert nur mit neuerer Drehung; sonst bleibt der iPhone-Stand.
- [Swift für watchOS baut nur in der CI] → Geteilte Logik und Tests lokal im `swift:6.1`-Container, Views zeilenweise reviewen, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“.
- [Bildschirmfotos auf 41/45 mm, große Schrift, VoiceOver, abgedunkelt und Rasten-Haptik brauchen Simulator oder Gerät] → Nachweis nach dem Merge mit dem nächsten TestFlight-Build, im PR und Abschlussbericht als offen ausgewiesen.

## Migration Plan

Keine Datenmigration. Uhr und iPhone dürfen in beliebiger Reihenfolge aktualisiert werden (Abschnitt „Vertrag“). Rücknahme durch Rückbau des PRs ohne Datenfolgen.
