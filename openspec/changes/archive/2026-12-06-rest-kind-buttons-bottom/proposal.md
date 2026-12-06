# Proposal

## Why

Unten im Trainingsscreen startet „Pause starten · M:SS“ nur die vorgewählte Pausenart. Wer zwischen Aufwärm- und normalen Pausen wechselt, muss dafür oben das Timer-Sheet öffnen. Die Pausenwahl gehört an die Stelle, die man nach dem Satz ohnehin antippt (Issue #701).

## What Changes

- Unten stehen statt einer Taste zwei Schnellstarts „Aufwärmen · M:SS“ und „Normal · M:SS“. Die Taste der vorgewählten Art übernimmt die bisherige Rolle (Signaltaste nach erfasstem Satz, sonst tonal); die andere ist tonal.
- Neuer Schalter „Zwei Pausentasten“ in den Training-Optionen unter „Anzeige“, standardmäßig an. Aus zeigt die bisherige Einzeltaste.
- Die Einstellung ist ein lokaler Gerätezustand des Kontos (`TrainingPreferences`), wie „RIR anzeigen“.

Non-Goals: freie Shortcut-Zeiten unten, Änderungen an Timer-Sheet, Pausenleiste, Autostart oder Pausenvorgaben, eine Trainings-Einstellungsseite unter „Mehr“.

Security: keine Auswirkungen; keine neuen Daten, Endpunkte oder externen Empfänger. Kein Breaking Change: fehlender gespeicherter Wert gilt als „an“.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `rest-timer`: Schnellstart unten mit zwei Pausenarten und abschaltbarer Einzeltaste.

## Impact

- Mobile: `workout_screen.dart` (untere Leiste), `workout_menu_sheet.dart`, `workout_view_model.dart`, `training_preferences.dart`.
- Kein Backend, keine API, kein Sync, kein MCP-Tool: reine Bedienvorliebe ohne Fitnessdaten; die Pausenvorgaben sind bereits über MCP verfügbar. Gehört zur privaten Kernjourney „Training erfassen“.
