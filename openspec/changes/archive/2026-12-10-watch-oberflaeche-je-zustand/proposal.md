# Proposal

## Why

Die Gainer-Watch-App legt in jedem Zustand alles untereinander in eine Scroll-Liste: Puls, Übung, „Satz 4 von 4“, Pause, Hinweise und darunter dauerhaft ein roter „Beenden“-Knopf. Das Wichtigste des Moments ist nicht hervorgehoben, und „Beenden“ liegt ständig im Griffbereich (Rückmeldung des Nutzers vom 2026-12-09, Issue #821). Mit #831 kennt das iPhone die von der Uhr gemessene Energie und Distanz; die Uhr zeigt sie noch nicht.

## What Changes

- Die Watch-App zeigt eine laufende Einheit auf zwei Seiten einer horizontalen `TabView`: rechts die **Hauptseite** (Start), links die **Steuerseite** mit seltenen Aktionen. Bei neuer Einheit, neuem Zustandstyp und nach jeder Aktion der Steuerseite springt sie auf die Hauptseite.
- Die Hauptseite zeigt je Zustand Titel, groß die Hauptinfo, höchstens eine Hauptaktion und unten eine Fußzeile (Puls bzw. Distanz und Energie):
  - Krafttraining: „Satz bereit“ mit Satzpunkten, „Satz n/m“ bzw. „Aufwärmen“ und „Ziel 80 kg × 8“; ohne Vorwert „Satz 1“ und „Werte am iPhone eintragen“; Pause mit Restzeit, „Nächster Satz“ bzw. „Nächste Übung“ und „−15 s“/„+15 s“; „Alle Sätze erledigt“ mit Dauer und „Training beenden“; „Noch keine Übung“.
  - Cardio: aktive Dauer groß, Zonenband 1–5 mit Zone als Wort und Puls, „Kein Signal“ ohne Puls; pausiert „Pausiert“ und „Fortsetzen“.
  - Erholung (Puls, „Ruhig bleiben · noch 0:38“) und Ruhemessung (Puls, „Ruhig sitzen bleiben.“).
  - Ohne erreichbares iPhone ersetzt „iPhone nicht erreichbar“ die Kopfzeile, Aktionen sind deaktiviert, die Steuerseite bietet „Auf der Uhr beenden“.
  - Abgedunkelt: gedimmt, ohne Knöpfe, Seitenpunkte und Farbflächen, Zonenband nur als Kontur.
- „Training beenden“, „Beenden“, „Pause“ und „Pause beenden“ wandern auf die Steuerseite.
- Neue Befehle `adjustRest` (±15 s) und `endRest` wirken wie die Tasten des Pausentimers am iPhone.
- Die Zustandslogik steckt in einer reinen Funktion `GainerWatchScreen.make(state:phoneReachable:workoutRunning:now:)` im geteilten Swift-Code; die Views zeichnen nur.
- `GainerWatchState` (Schema 1) erhält optionale Felder für Satzpunkte, Übungswechsel, Ende und die gezählten Uhrwerte; `GainerWatchMessage` erhält `deltaSeconds`. Pigeon `PlatformWatchState` und `PlatformWatchCommand` reichen sie durch.
- Das iPhone füllt die neuen Felder im `WatchSessionCoordinator`, sendet Energie und Distanz höchstens alle 10 s neu und führt die Pausenbefehle über den Pausentimer des aktiven Trainings aus.

Non-Goals: Eingabe von Werten mit der Krone (#832), Zielbereich-Status („Zu hoch“/„Zu niedrig“) und neue Haptik auf der Uhr, Start auf der Uhr (#788), Mobilitätsblöcke auf der Uhr, Komplikationen und Smart Stack, eine GPS-Strecke vom iPhone (#823 ordnet sie selbst vor die Uhrdistanz ein). Der Leerlauf der Uhr bleibt unverändert.

Keine Breaking Changes: Schema bleibt 1, alle neuen Felder sind optional; `setLabel` bleibt für alte Uhren. Eine alte Uhr mit neuem iPhone zeigt weiter den heutigen Inhalt; eine neue Uhr mit altem iPhone bietet die Pausenaktionen nicht an. Kein Sync-, API- oder Backend-Vertrag ändert sich, keine Sync-Protokollerhöhung.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: „Apple Watch im Krafttraining“ (Inhalt je Zustand, Steuerseite), „Training von der Uhr beenden“ (Ort: Steuerseite bzw. Hauptaktion bei allen erledigten Sätzen); neu „Pause von der Uhr anpassen“ und „Fußzeile der Uhr im Krafttraining“.
- `cardio`: „Watch-App während Cardio“ (Dauer groß, Zonenband, Energie und Distanz), „Pause von der Uhr“ (Steuerseite, „Fortsetzen“ auf der Hauptseite), „Uhr ohne iPhone beenden“ (Steuerseite, Statuszeile); neu „Aufbau der Watch-App“, „Abgedunkelte Uhr“ und „Erholung und Ruhemessung auf der Uhr“.

## Impact

- **Swift (geteilt):** `GainerWatchContracts.swift`, neue Datei `GainerWatchScreen.swift` (Runner und GainerWatch in `project.pbxproj`).
- **Watch-App:** `WatchViews.swift` neu gegliedert, `WatchPhoneLink.swift` (neue Befehle).
- **iPhone nativ:** `NativeWatchConnectivity.swift` (Felder und `deltaSeconds` durchreichen); Pigeon `pigeons/mobile_platform_api.dart` mit generiertem Dart- und Swift-Code.
- **Dart:** `watch_platform.dart`, `pigeon_watch_platform.dart`, `watch_session_coordinator.dart`, `CardioSessionController` (gemessene Distanz nach Rangfolge als Getter).
- **Backend, Sync, MCP:** keine Änderung; die Uhr zeigt nur Werte, die das iPhone schon kennt. MCP-Skills erwähnen die Watch-Oberfläche nicht.
- **Sicherheit und Datenschutz:** Daten fließen nur zwischen eigener Uhr und eigenem iPhone; Befehle gelten nur für die Session-ID der laufenden Einheit, der Nutzer kommt weiter aus der Kontositzung. Keine neue Datenkategorie, kein neuer Empfänger, keine neue Speicherung; `deploy/Caddyfile` („Die Uhr zeigt die laufende Einheit und kann sie bedienen“) bleibt wahr, Privacy-Manifeste unverändert.
- **Phase:** private Kernjourney (Training und Cardio).
