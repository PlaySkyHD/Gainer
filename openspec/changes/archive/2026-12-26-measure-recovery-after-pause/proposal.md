# Proposal

## Why

Beendet der Nutzer eine Cardio-Einheit aus der Pause heraus, fehlt der Erholungspuls. Über „Beenden“ ohne Pause wird er gemessen. #789 hatte die Messung in der Pause ausgeschlossen, weil der Puls dann schon gesunken ist. Der Nutzer meldet das als Fehler (Issue #1231). Der Puls läuft in der Pause weiter mit, daher lässt sich der Abfall korrekt ab Pausenbeginn bestimmen.

## What Changes

- Beenden in der Pause misst die Erholung ab Pausenbeginn: Startwert aus den letzten 10 s davor, Endwert 55–65 s danach.
- Ist das Fenster noch offen, fragt der Beenden-Dialog: „Erholung messen“ oder „Ohne Messung beenden“ (Nutzerwunsch, etwa nach versehentlicher Pause). Beim Messen zeigt die App die Restzeit. Ist das Fenster vorbei, wertet die App die Werte aus der Pause sofort aus.
- Einheiten unter 60 s behalten ihren Dialog. „Beenden“ auf der Uhr fragt weiterhin nicht und misst; Überspringen bleibt möglich.
- Ohne Pulswerte im Fenster bleibt die Einheit wie bisher ohne Erholungswerte.

Non-Goals: Ende und Dauer der Einheit (weiterhin Pausenbeginn), API, Datenmodell und Erholungsanzeige. Nach einem App-Neustart in der Pause fehlen die Rohwerte von davor; dann entfällt die Erholung. Keine Security-Auswirkungen, keine Breaking Changes. Zuordnung: Training erfassen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `cardio`: „Erholungspuls“ gilt auch beim Beenden in der Pause. „Beenden in der Pause“ schließt die Messung nicht mehr aus.

## Impact

`apps/mobile/lib/ui/features/cardio/cardio_session_controller.dart`, `cardio_live_screen.dart` und Tests.
